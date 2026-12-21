import base64
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
from typing import NamedTuple
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parent
OWNER = "Alec-Vitalievich"
OUT = ROOT / "IPA-Output"

class App(NamedTuple):
    slug: str
    name: str
    folder: str
    bundle: str
    target: str
    subtitle: str
    @property
    def repo(self):
        return OWNER + "/" + self.slug
    @property
    def site(self):
        return "https://alec-vitalievich.github.io/" + self.slug + "/"
    @property
    def source(self):
        return f"https://raw.githubusercontent.com/{self.repo}/gh-pages/source.json"
    @property
    def ipa(self):
        return self.folder + ".ipa"
    def download(self, version):
        return f"https://github.com/{self.repo}/releases/download/v{version}/{self.ipa}"

APP = App('Relev-', 'Relevé', 'Releve', 'studio.releve.Training', 'Releve', 'Ballet & strength journal')

def require(ok, message):
    if not ok:
        raise ValueError(message)

def numbers(version):
    require(re.fullmatch(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", version), "Expected a version like 2.2.1.")
    return tuple(map(int, version.split(".")))

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def inspect_ipa(app, path):
    with ZipFile(path) as z:
        names = z.namelist()
        require(z.testzip() is None and len(set(names)) == len(names), "Invalid or duplicate IPA contents.")
        require(all(n.startswith("Payload/") and ".." not in n.split("/") and
                    not n.lower().endswith((".mobileprovision",".p12",".pem",".key",".p8",".cer")) and
                    "/_CodeSignature/" not in n for n in names), "Unexpected files or signing material. Use a fresh unsigned build.")
        root = f"Payload/{app.target}.app/"
        require([n for n in names if re.fullmatch(r"Payload/[^/]+[.]app/Info.plist",n)] == [root+"Info.plist"], "Wrong main app.")
        def check(prefix, bundle):
            pl = plistlib.loads(z.read(prefix+"Info.plist"))
            require(pl["CFBundleIdentifier"] == bundle, "Bundle ID mismatch. Expected "+bundle)
            require(pl["CFBundleSupportedPlatforms"] == ["iPhoneOS"], "Not a physical iPhone build.")
            require(z.getinfo(prefix+pl["CFBundleExecutable"]).file_size > 0, "Missing executable.")
            numbers(pl["CFBundleShortVersionString"])
            return pl
        pl = check(root, app.bundle)
        if app.target == "PetalStudy":
            ext = check(root+"PlugIns/PetalMonitor.appex/", app.bundle+".Monitor")
            require(all(ext[k] == pl[k] for k in ["CFBundleVersion","CFBundleShortVersionString"]), "Monitor version mismatch.")
    version = pl["CFBundleShortVersionString"]
    return dict(version=version, buildVersion=str(pl["CFBundleVersion"]), size=path.stat().st_size,
                sha256=digest(path), minOSVersion=pl.get("MinimumOSVersion","17.0"),
                downloadURL=app.download(version))

def make_feed(app, feed, info, notes):
    require(feed["identifier"] == app.bundle+".source" and feed["sourceURL"] == app.source, "Unexpected source identity.")
    require(len(feed["apps"]) == 1, "Expected one app in this source.")
    entry = feed["apps"][0]
    require(entry["bundleIdentifier"] == app.bundle, "Unexpected app identity.")
    previous = entry["versions"]
    if previous:
        require(numbers(info["version"]) > numbers(previous[0]["version"]), "Increase the version before publishing.")
        require(int(info["buildVersion"]) > int(previous[0]["buildVersion"]), "Increase the build number.")
    version = dict(info, date=dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), localizedDescription=notes)
    return dict(feed, apps=[dict(entry, versions=[version]+previous)])

def api(app, endpoint, body=None):
    command = ["gh","api","repos/"+app.repo+"/"+endpoint]
    data = None
    if body is not None:
        command += ["--method","PUT","--input","-"]
        data = json.dumps(body).encode()
    return json.loads(subprocess.check_output(command,input=data))

def fetch_feed(app):
    obj=api(app,"contents/source.json?ref=gh-pages")
    return obj["sha"],json.loads(base64.b64decode(obj["content"]))


def metadata():
    pl = plistlib.loads((ROOT/"App/Info.plist").read_bytes())
    version, build = pl["CFBundleShortVersionString"], pl["CFBundleVersion"]
    numbers(version)
    require(build.isdigit() and int(build)>0, "Use a positive integer build number.")
    if APP.target == "PetalStudy":
        monitor = plistlib.loads((ROOT/"Monitor/Info.plist").read_bytes())
        require(all(monitor[k] == pl[k] for k in ("CFBundleVersion","CFBundleShortVersionString")), "Update both Info.plist files together.")
    return version,build

def main():
    app=APP
    require(os.environ.get("GITHUB_REPOSITORY",app.repo)==app.repo,"Unexpected repository")
    version,build=metadata()
    stage=sys.argv[1]
    path=OUT/app.ipa
    if stage=="build":
        subprocess.run(["bash","BUILD-IPA.command",app.bundle],check=True,stdin=subprocess.DEVNULL)
        info=inspect_ipa(app,path)
        require((info["version"],info["buildVersion"])==(version,build),"Unexpected IPA version")
        print("Checked",app.ipa,version,build)
        return
    sha,feed=fetch_feed(app)
    require(len(feed["apps"])==1 and feed["apps"][0]["bundleIdentifier"]==app.bundle and feed["sourceURL"]==app.source and feed["identifier"]==app.bundle+".source","Check the existing source identity.")
    previous=feed["apps"][0]["versions"]
    if previous and numbers(previous[0]["version"]) >= numbers(version):
        print("No new version to publish",version)
        return
    require(not previous or int(build)>int(previous[0]["buildVersion"]),"Increase CFBundleVersion too.")
    if stage=="plan":
        with open(os.environ["GITHUB_OUTPUT"],"a") as out: print("publish=yes",file=out)
        return
    require(stage=="publish","Unknown action")
    commit=os.environ["GITHUB_SHA"]
    require(api(app,"commits/main")["sha"]==commit,"The main branch has advanced. Run again on main.")
    info=inspect_ipa(app,path)
    require((info["version"],info["buildVersion"])==(version,build),"IPA version mismatch")
    tag="v"+version
    notes=subprocess.check_output(["git","log","-1","--format=%s"],text=True).strip()
    make_feed(app,feed,info,notes)  # Validate before creating a tag.
    releases=api(app,"releases?per_page=100")
    old=next((r for r in releases if r["tag_name"]==tag),None)
    if old:
        require(old["target_commitish"]==commit,"Existing tag belongs to another commit")
    else:
        subprocess.run(["gh","release","create",tag,str(path),"--repo",app.repo,"--target",commit,
            "--title",app.name+" "+version,"--notes",notes+"\n\n[Install with BariStore]("+app.site+"#install)\n\nUnsigned iPhone and iPad IPA. SHA-256 "+info["sha256"]],check=True)
    release=api(app,"releases/tags/"+tag)
    require(not release["draft"] and not release["prerelease"],"Release not public")
    asset=next(a for a in release["assets"] if a["name"]==app.ipa)
    require(asset["browser_download_url"]==info["downloadURL"],"Unexpected download location")
    remote=OUT/"verified.ipa"
    subprocess.run(["curl","--proto","=https","-fsSL","--max-time","120","--retry","5","--retry-all-errors",
        info["downloadURL"],"-o",str(remote)],check=True)
    verified=inspect_ipa(app,remote)
    require(verified["size"]==asset["size"] and verified["version"]==version and verified["buildVersion"]==build,"Invalid public asset")
    if old:
        require(verified["sha256"]==release["body"].split()[-1],"Existing asset failed integrity check")
    else:
        require(verified==info,"Upload failed integrity check")
    require(api(app,"commits/main")["sha"]==commit,"The main branch has advanced.")
    updated=make_feed(app,feed,verified,notes)
    content=base64.b64encode((json.dumps(updated,indent=2,ensure_ascii=False)+"\n").encode()).decode()
    api(app,"contents/source.json",dict(branch="gh-pages",message="List "+app.name+" "+tag+" in BariStore",sha=sha,content=content))
    require(fetch_feed(app)[1]==updated,"Feed verification failed")
    print("Published",app.name,tag,app.source)

if __name__=="__main__": main()
