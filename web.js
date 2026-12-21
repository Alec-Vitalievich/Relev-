const $ = id => document.getElementById(id);
const {repo,bundle,file} = document.body.dataset;
const source = 'https://raw.githubusercontent.com/Alec-Vitalievich/'+repo+'/gh-pages/source.json';
const prefix = 'https://github.com/Alec-Vitalievich/'+repo+'/releases/download/';
$('address').textContent=source;
$('copy').onclick=async()=>{
  try { await navigator.clipboard.writeText(source); $('copy').textContent='Copied'; }
  catch { window.getSelection().selectAllChildren($('address')); $('copy').textContent='Select Copy from the menu'; }
};
$('bari').href='ashell://'+encodeURIComponent('baristore open source '+source);
async function check(){
  try {
    const response=await fetch('./source.json',{cache:'no-store'});
    if(!response.ok) throw Error();
    const feed=await response.json();
    if(!feed.apps.length) return;
    const v=feed.apps.find(a=>a.bundleIdentifier===bundle).versions[0];
    if(!/^\d+\.\d+\.\d+$/.test(v.version)||v.downloadURL!==prefix+'v'+v.version+'/'+file||!(v.size>0))throw Error();
    $('status').textContent='Version '+v.version+' · '+(v.size/1048576).toFixed(1)+' MB. Open in BariStore to review the source and confirm installation.';
    $('bari').href='ashell://'+encodeURIComponent('baristore open sourceapp '+source+' '+bundle);
    $('bari').textContent='Open in BariStore →';
    $('ipa').href=v.downloadURL;
    $('ipa').hidden=false;
    
  } catch { /* Keep the static installation links available offline. */ }
}
check();
const titles=["Today", "Exercise guide", "Set logger", "Progress", "Calendar"];
let i=1;
function show(delta){
 i=(i+delta+titles.length)%titles.length;
 $('screen').src='screen'+i+'.png';
 $('screen').alt=titles[i];
 $('label').textContent=titles[i];
 $('position').textContent=(i+1)+' / '+titles.length;
}
$('prev').onclick=()=>show(-1);
$('next').onclick=()=>show(1);
show(0);
