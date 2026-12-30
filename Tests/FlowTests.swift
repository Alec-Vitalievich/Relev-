import XCTest

@MainActor final class FlowTests: XCTestCase {
    let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
    }
    func launch(_ fresh: Bool = true, _ more: [String] = []) {
        app.launchArguments = (fresh ? ["-UITest", "-Fresh"] : ["-UITest"]) + more
        app.launch()
        XCTAssertTrue(app.buttons["startWorkout"].waitForExistence(timeout:12))
    }

    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout:6), "Missing \(element)", file:file, line:line)
        element.tap()
    }
    func shot(_ title:String) {
        Thread.sleep(forTimeInterval:0.55)
        let a = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        a.name = title
        a.lifetime = .keepAlways
        add(a)
    }
    func testLogAndResume() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["set-0"])
        tap(app.buttons["nextExercise"])
        let weight = app.textFields["weight-0"]
        tap(weight)
        weight.typeText("12.5")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertEqual(app.textFields["weight-1"].value as? String,"12.5")
        tap(app.buttons["set-0"])
        // Correcting a checked set leaves it checked.
        let reps = app.textFields["count-0"]
        reps.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
        reps.typeText(XCUIKeyboardKey.delete.rawValue + "8")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertEqual(reps.value as? String,"8")
        XCTAssertEqual(app.buttons["set-0"].label,"Undo set 1")
        shot("Logging")
        tap(app.buttons["Save for later"])
        app.terminate()
        launch(false)
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.staticTexts["Goblet squat"].waitForExistence(timeout:5))
        XCTAssertEqual(app.textFields["weight-0"].value as? String,"12.5")
        tap(app.buttons["finishWorkout"])
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.staticTexts["workoutSaved"].waitForExistence(timeout:6))
        shot("Finish")
        tap(app.buttons["leaveFinish"])
        XCTAssertTrue(app.buttons["savedWorkout"].waitForExistence(timeout:6))
        // The calendar can’t open a sheet until the workout has finished sliding away.
        XCTAssertTrue(app.buttons["finishWorkout"].waitForNonExistence(timeout:6))
        shot("Calendar")
        tap(app.buttons["savedWorkout"])
        XCTAssertTrue(app.staticTexts["12.5 kg × 8 reps"].waitForExistence(timeout:5))
        tap(app.buttons["Done"])
        tap(app.buttons["Progress"])
        XCTAssertTrue(app.staticTexts["Weekly weight plan"].waitForExistence(timeout:5))
        XCTAssertTrue(app.descendants(matching:.any)["bestSet"].firstMatch.waitForExistence(timeout:5))
        shot("Progress")
        tap(app.buttons["Today"])
        // The home screen automatically selects the next uncompleted training day.
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        XCTAssertTrue(app.staticTexts["12.5 kg"].waitForExistence(timeout:5))
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-goblet"])
        XCTAssertTrue(app.textFields["weight-0"].waitForExistence(timeout:5))
        XCTAssertEqual(app.textFields["weight-0"].value as? String,"12.5")
        shot("NextWorkout")
    }

    func testPlates() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-rdl"])
        XCTAssertTrue(app.buttons["jump-rdl"].waitForNonExistence(timeout:6))
        XCTAssertFalse(app.staticTexts["plates"].exists)
        let weight = app.textFields["weight-0"]
        tap(weight)
        weight.typeText("62.5")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertTrue(app.staticTexts["Each side: 20 + 1.25"].waitForExistence(timeout:5))
        shot("Plates")
        tap(app.buttons["Save for later"])
        XCTAssertTrue(app.buttons["finishWorkout"].waitForNonExistence(timeout:6))
        tap(app.buttons["Settings"])
        tap(app.buttons["barSettings"])
        tap(app.buttons["barWeight"])
        tap(app.buttons["15 kg"])
        shot("BarAndPlates")
        tap(app.navigationBars["Bar and plates"].buttons.firstMatch)
        tap(app.buttons["Done"])
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.staticTexts["Each side: 20 + 2.5 + 1.25"].waitForExistence(timeout:5))
    }

    /// Drags the page up until an element is clear of the buttons at the bottom.
    func reveal(_ element: XCUIElement) {
        let bar = app.buttons["nextExercise"]
        for _ in 0..<5 where element.frame.maxY > bar.frame.minY - 20 { nudge() }
    }
    func nudge() {
        app.coordinate(withNormalizedOffset:CGVector(dx:0.12,dy:0.6))
            .press(forDuration:0.05,thenDragTo:app.coordinate(withNormalizedOffset:CGVector(dx:0.12,dy:0.4)),withVelocity:.slow,thenHoldForDuration:0.2)
    }

    func testWarmUps() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-rdl"])
        XCTAssertTrue(app.buttons["jump-rdl"].waitForNonExistence(timeout:6))
        XCTAssertFalse(app.buttons["warmUp-0"].exists)
        let weight = app.textFields["weight-0"]
        reveal(weight)
        tap(weight)
        weight.typeText("60")
        XCTAssertFalse(app.buttons["warmUp-0"].exists)
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertTrue(app.buttons["warmUp-2"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["warmUp-1"].label.contains("30 kg × 6 reps"))
        tap(app.buttons["warmUp-0"])
        XCTAssertTrue(app.buttons["warmUp-0"].isSelected)
        shot("WarmUps")
        tap(app.buttons["set-0"])
        XCTAssertTrue(app.buttons["warmUp-0"].waitForNonExistence(timeout:5))
        // Goblet squats work the same area, so one lighter set is enough.
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-goblet"])
        XCTAssertTrue(app.buttons["jump-goblet"].waitForNonExistence(timeout:6))
        reveal(weight)
        tap(weight)
        weight.typeText("20")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertTrue(app.buttons["warmUp-0"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["warmUp-1"].exists)
        shot("OneWarmUp")
    }

    func testChangeWorkout() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-bug"])
        XCTAssertTrue(app.buttons["jump-bug"].waitForNonExistence(timeout:6))
        reveal(app.buttons["Add set"])
        tap(app.buttons["Add set"])
        XCTAssertTrue(app.buttons["set-3"].waitForExistence(timeout:5))
        tap(app.buttons["Remove set"])
        tap(app.buttons["Remove set"])
        XCTAssertTrue(app.buttons["set-2"].waitForNonExistence(timeout:5))
        shot("ChangedSets")
        // Your own note appears under the name.
        tap(app.buttons["Exercise guide"])
        let note = app.descendants(matching:.any)["exerciseNote"].firstMatch
        for _ in 0..<4 where !note.isHittable { app.swipeUp() }
        tap(note)
        note.typeText("Band round feet")
        shot("NoteGuide")
        tap(app.navigationBars["Exercise guide"].buttons["Done"])
        XCTAssertTrue(app.descendants(matching:.any)["pinnedNote"].firstMatch.waitForExistence(timeout:5))
        shot("PinnedNote")
        tap(app.buttons["workoutList"])
        let add = app.buttons["addToWorkout"]
        for _ in 0..<6 where !add.isHittable { app.swipeUp() }
        tap(add)
        let search = app.textFields["Search exercises"]
        tap(search)
        search.typeText("curl")
        shot("AddToWorkout")
        tap(app.buttons["library-curl"])
        XCTAssertTrue(app.staticTexts["Biceps curl"].waitForExistence(timeout:6))
        shot("AddedExercise")
        tap(app.buttons["Save for later"])
        app.terminate()
        launch(false)
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.staticTexts["Biceps curl"].waitForExistence(timeout:6))
    }

    /// Runs after testLogAndResume of the published version, which leaves a saved workout and one in progress.
    func testUpdateKeepsLog() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["UPDATED"] != nil)
        launch(false)
        shot("UpdatedToday")
        tap(app.buttons["Calendar"])
        tap(app.buttons["savedWorkout"])
        XCTAssertTrue(app.staticTexts["12.5 kg × 8 reps"].waitForExistence(timeout:5))
        shot("UpdatedWorkout")
        tap(app.buttons["Done"])
        // The calendar has a Today button of its own.
        tap(app.buttons["Progress"])
        tap(app.buttons["Today"])
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.staticTexts["Goblet squat"].waitForExistence(timeout:6))
        XCTAssertEqual(app.textFields["weight-0"].value as? String,"12.5")
        tap(app.buttons["set-0"])
        tap(app.buttons["Save for later"])
        app.terminate()
        launch(false)
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.buttons["set-0"].waitForExistence(timeout:6))
        XCTAssertEqual(app.buttons["set-0"].label,"Undo set 1")
        shot("UpdatedDraft")
    }

    func testBackupFiles() {
        app.launchArguments = ["-UITest","-Fresh","-BackupCheck"]
        app.launch()
        let alert = app.alerts["Storage"]
        XCTAssertTrue(alert.waitForExistence(timeout:12))
        XCTAssertTrue(alert.staticTexts["Backups are safe"].exists, alert.debugDescription)
    }

    func testReminders() {
        let phone = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        launch()
        // Every day of the week, so the result doesn’t depend on today.
        tap(app.buttons["Routines"])
        tap(app.buttons["routine-Strength & Stability"])
        for day in ["Tue","Wed","Thu","Fri","Sat","Sun"] { tap(app.buttons[day]) }
        tap(app.buttons["Save"])
        XCTAssertTrue(app.buttons["Save"].waitForNonExistence(timeout:6))
        tap(app.buttons["Today"])
        tap(app.buttons["Settings"])
        let toggle = app.switches["trainingReminder"].firstMatch
        func find() { for _ in 0..<7 where !toggle.exists || !toggle.isHittable { app.swipeUp() } }
        find()
        XCTAssertEqual(toggle.value as? String,"0")
        toggle.switches.firstMatch.tap()
        let allow = phone.buttons["Allow"]
        if allow.waitForExistence(timeout:8) { shot("ReminderPermission"); allow.tap() }
        XCTAssertTrue(app.descendants(matching:.any)["reminderTime"].firstMatch.waitForExistence(timeout:6))
        XCTAssertEqual(toggle.value as? String,"1")
        XCTAssertTrue(app.staticTexts["reminderNote"].label.hasPrefix("Next: "))
        shot("Reminders")
        tap(app.buttons["Done"])
        app.terminate()
        // It is remembered, and iOS holds four weeks of reminders.
        app.launchArguments = ["-UITest","-ReminderCheck"]
        app.launch()
        let alert = app.alerts["Storage"]
        XCTAssertTrue(alert.waitForExistence(timeout:12))
        let text = alert.staticTexts.element(boundBy:1).label
        XCTAssertTrue(["27 reminders waiting","28 reminders waiting"].contains(text),text)
        app.terminate()
        // One really arrives.
        app.launchArguments = ["-UITest","-ReminderSoon"]
        app.launch()
        XCTAssertTrue(app.buttons["startWorkout"].waitForExistence(timeout:12))
        XCUIDevice.shared.press(.home)
        let banner = phone.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@","About ")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout:70))
        shot("ReminderBanner")
        // Switching it off clears them.
        launch(false)
        tap(app.buttons["Settings"])
        find()
        XCTAssertEqual(toggle.value as? String,"1")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching:.any)["reminderTime"].firstMatch.waitForNonExistence(timeout:6))
        shot("RemindersOff")
        tap(app.buttons["Done"])
        app.terminate()
        app.launchArguments = ["-UITest","-ReminderCheck"]
        app.launch()
        XCTAssertTrue(app.alerts["Storage"].waitForExistence(timeout:12))
        XCTAssertTrue(app.alerts["Storage"].staticTexts["0 reminders waiting"].exists)
    }

    func testShortWorkout() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        XCTAssertTrue(app.staticTexts["13 exercises"].waitForExistence(timeout:5))
        shot("ShortChoice")
        tap(app.buttons["short-20"])
        XCTAssertTrue(app.staticTexts["6 exercises"].waitForExistence(timeout:5))
        shot("ShortChosen")
        // Tapping again brings the full routine back.
        tap(app.buttons["short-20"])
        XCTAssertTrue(app.staticTexts["13 exercises"].waitForExistence(timeout:5))
        tap(app.buttons["short-20"])
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.buttons["workoutList"].waitForExistence(timeout:6))
        XCTAssertEqual(app.buttons["workoutList"].label,"1 of 6")
        tap(app.buttons["set-0"])
        tap(app.buttons["nextExercise"])
        XCTAssertTrue(app.staticTexts["Goblet squat"].waitForExistence(timeout:5))
        let weight = app.textFields["weight-0"]
        tap(weight)
        weight.typeText("10")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertFalse(app.buttons["set-2"].exists)
        tap(app.buttons["set-0"])
        tap(app.buttons["set-1"])
        shot("ShortWorkout")
        tap(app.buttons["Save for later"])
        XCTAssertTrue(app.buttons["finishWorkout"].waitForNonExistence(timeout:6))
        XCTAssertFalse(app.buttons["short-20"].exists)
        // The shorter version is saved with the workout in progress.
        app.terminate()
        launch(false)
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.buttons["workoutList"].waitForExistence(timeout:6))
        XCTAssertEqual(app.buttons["workoutList"].label,"2 of 6")
        tap(app.buttons["finishWorkout"])
        tap(app.buttons["Save workout"])
        tap(app.buttons["leaveFinish"])
        XCTAssertTrue(app.buttons["savedWorkout"].waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["leaveFinish"].waitForNonExistence(timeout:6))
        // Next time, the full routine carries on from the same weight and reps.
        tap(app.buttons["Progress"])
        tap(app.buttons["Today"])
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        XCTAssertTrue(app.staticTexts["13 exercises"].waitForExistence(timeout:5))
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-goblet"])
        XCTAssertTrue(app.buttons["set-2"].waitForExistence(timeout:6))
        XCTAssertEqual(app.textFields["weight-2"].value as? String,"10")
        shot("AfterShort")
    }

    /// Made-up workouts, for the pictures on the website and in Preview.
    func testWebsitePictures() {
        launch(true,["-History"])
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        shot("WebToday")
        tap(app.buttons["Library"])
        shot("WebLibrary")
        tap(app.buttons["library-goblet"])
        XCTAssertTrue(app.staticTexts["Goblet squat"].waitForExistence(timeout:5))
        shot("WebTechnique")
        tap(app.buttons["Done"])
        tap(app.buttons["Routines"])
        shot("WebRoutines")
        tap(app.buttons["Today"])
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["set-0"])
        tap(app.buttons["nextExercise"])
        XCTAssertTrue(app.staticTexts["Goblet squat"].waitForExistence(timeout:5))
        tap(app.buttons["set-0"])
        shot("WebWorkout")
        tap(app.buttons["set-1"])
        tap(app.buttons["set-2"])
        tap(app.buttons["finishWorkout"])
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.staticTexts["workoutSaved"].waitForExistence(timeout:6))
        shot("WebFinish")
        tap(app.buttons["leaveFinish"])
        XCTAssertTrue(app.buttons["leaveFinish"].waitForNonExistence(timeout:6))
        shot("WebCalendar")
        tap(app.buttons["Progress"])
        shot("WebProgress")
        nudge()
        nudge()
        shot("WebChart")
    }

    func testLargestBarre() {
        launch(true,["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"])
        tap(app.buttons["Routines"])
        let short = app.buttons["barre-Short"]
        for _ in 0..<8 where !short.isHittable { app.swipeUp() }
        shot("LargeBarreCard")
        tap(short)
        tap(app.buttons["Pause class"])
        shot("LargeBarre")
    }

    func testLargestText() {
        launch(true,["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"])
        tap(app.buttons["short-20"])
        shot("LargeShort")
        tap(app.buttons["short-20"])
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["set-0"])
        shot("LargeWorkout")
        app.swipeUp()
        shot("LargeSets")
        tap(app.buttons["Save for later"])
        tap(app.buttons["Calendar"])
        shot("LargeCalendar")
        tap(app.buttons["Progress"])
        tap(app.buttons["Today"])
        tap(app.buttons["startWorkout"])
        tap(app.buttons["finishWorkout"])
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.buttons["leaveFinish"].waitForExistence(timeout:6))
        shot("LargeFinish")
    }

    func testCommaWeights() {
        launch(true,["-AppleLocale","de_DE"])
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-rdl"])
        XCTAssertTrue(app.buttons["jump-rdl"].waitForNonExistence(timeout:6))
        let weight = app.textFields["weight-0"]
        reveal(weight)
        tap(weight)
        weight.typeText("62,5")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        XCTAssertEqual(app.textFields["weight-1"].value as? String,"62,5")
        XCTAssertTrue(app.staticTexts["Each side: 20 + 1,25"].waitForExistence(timeout:5))
        shot("CommaWeights")
    }

    func testBarreClass() {
        launch(true,["-FastClass"])
        XCTAssertFalse(app.staticTexts["Your weight plan"].exists)
        tap(app.buttons["Routines"])
        let short = app.buttons["barre-Short"]
        for _ in 0..<6 where !short.isHittable { app.swipeUp() }
        shot("BarreCard")
        tap(short)
        tap(app.buttons["Pause class"])
        XCTAssertTrue(app.buttons["Resume class"].waitForExistence(timeout:4))
        shot("BarrePaused")
        tap(app.buttons["Skip move"])
        XCTAssertTrue(app.staticTexts["Move 2 of 6"].waitForExistence(timeout:4))
        tap(app.buttons["Back"])
        XCTAssertTrue(app.staticTexts["Move 1 of 6"].waitForExistence(timeout:4))
        tap(app.buttons["Resume class"])
        XCTAssertTrue(app.staticTexts["Move 3 of 6"].waitForExistence(timeout:20))
        shot("BarreClass")
        XCTAssertTrue(app.staticTexts["workoutSaved"].waitForExistence(timeout:60))
        shot("BarreFinish")
        tap(app.buttons["leaveFinish"])
        XCTAssertTrue(app.buttons["savedWorkout"].waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["leaveFinish"].waitForNonExistence(timeout:6))
        shot("BarreCalendar")
        tap(app.buttons["savedWorkout"])
        XCTAssertTrue(app.staticTexts["Barre class"].waitForExistence(timeout:5))
        shot("BarreDetails")
        tap(app.buttons["Done"])
        tap(app.buttons["Progress"])
        XCTAssertTrue(app.staticTexts["Weekly weight plan"].waitForExistence(timeout:5))
        shot("BarreProgress")
        // Leaving early keeps nothing when no move was finished.
        tap(app.buttons["Routines"])
        for _ in 0..<6 where !short.isHittable { app.swipeUp() }
        tap(short)
        tap(app.buttons["Leave class"])
        tap(app.alerts.buttons["Leave without saving"])
        XCTAssertTrue(app.buttons["Leave class"].waitForNonExistence(timeout:6))
    }

    func testPoundsReadWell() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-rdl"])
        XCTAssertTrue(app.buttons["jump-rdl"].waitForNonExistence(timeout:6))
        let weight = app.textFields["weight-0"]
        reveal(weight)
        tap(weight)
        weight.typeText("40")
        if app.buttons["Done"].isHittable { app.buttons["Done"].tap() }
        tap(app.buttons["Save for later"])
        XCTAssertTrue(app.buttons["finishWorkout"].waitForNonExistence(timeout:6))
        tap(app.buttons["Settings"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Unit")).firstMatch)
        tap(app.buttons["Pounds"])
        tap(app.buttons["Done"])
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(weight.waitForExistence(timeout:6))
        XCTAssertEqual(weight.value as? String,"88")
        shot("Pounds")
    }

    func testHoldTimer() {
        launch()
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-side"])
        XCTAssertTrue(app.buttons["jump-side"].waitForNonExistence(timeout:6))
        let start = app.buttons["Time 20 sec / side"]
        reveal(start)
        tap(start)
        let timer = app.descendants(matching:.any)["holdTimer"].firstMatch
        func wait(_ text: String,_ seconds: TimeInterval) {
            let shown = expectation(for:NSPredicate(format:"label BEGINSWITH %@",text),evaluatedWith:timer)
            self.wait(for:[shown],timeout:seconds)
        }
        wait("Get ready",4)
        wait("First side",9)
        shot("FirstSide")
        wait("Change sides",26)
        wait("Second side",10)
        wait("Both sides complete",26)
        shot("HoldDone")
    }

    func testCustomExercise() {
        launch()
        tap(app.buttons["Library"])
        tap(app.buttons["New exercise"])
        let name = app.textFields["Name"]
        tap(name)
        name.typeText("Cable pul")
        tap(app.buttons["Save"])
        let made = app.buttons.matching(NSPredicate(format:"label CONTAINS %@","Cable pul")).firstMatch
        tap(made)
        let edit = app.buttons["Edit exercise"]
        for _ in 0..<5 where !edit.isHittable { app.swipeUp() }
        shot("CustomGuide")
        tap(edit)
        let old = app.textFields["Name"]
        XCTAssertTrue(old.waitForExistence(timeout:5))
        old.coordinate(withNormalizedOffset:CGVector(dx:0.95,dy:0.5)).tap()
        old.typeText("l")
        shot("EditCustom")
        tap(app.buttons["Save"])
        XCTAssertTrue(app.staticTexts["Cable pull"].waitForExistence(timeout:6))
        tap(app.buttons["Delete exercise"])
        tap(app.alerts.buttons["Delete"])
        XCTAssertTrue(app.staticTexts["No exercises found"].waitForExistence(timeout:6))
    }

    /// The log is written away from the screen, so typing stays quick after sixty weeks.
    func testLongLogKeepsSaving() {
        app.launchArguments = ["-UITest","-Fresh","-History"]
        app.launch()
        tap(app.buttons["startWorkout"])
        tap(app.buttons["set-0"])
        XCUIDevice.shared.press(.home)
        app.terminate()
        launch(false)
        tap(app.buttons["startWorkout"])
        XCTAssertEqual(app.buttons["set-0"].label,"Undo set 1")
    }

    func testWeekAndLongChart() {
        app.launchArguments = ["-UITest","-Fresh","-History"]
        app.launch()
        tap(app.buttons["Progress"])
        let title = app.staticTexts["weekTitle"]
        XCTAssertTrue(title.waitForExistence(timeout:6))
        // Nothing is logged this week yet, so last week shows first.
        XCTAssertEqual(title.label,"Last week")
        shot("WeekReview")
        tap(app.buttons["Previous week"])
        XCTAssertEqual(title.label,"2 weeks ago")
        tap(app.buttons["Next week"])
        tap(app.buttons["Next week"])
        XCTAssertEqual(title.label,"This week")
        XCTAssertFalse(app.buttons["Next week"].isEnabled)
        shot("EmptyWeek")
        let count = app.staticTexts["chartCount"]
        XCTAssertEqual(count.label,"12 of 60 sessions")
        nudge()
        shot("ChartRecent")
        tap(app.buttons["Year"])
        XCTAssertEqual(count.label,"53 of 60 sessions")
        shot("ChartYear")
        tap(app.buttons["All"])
        XCTAssertEqual(count.label,"All 60 sessions")
        shot("ChartAll")
    }

    func testLibraryAndBuilder() {
        launch()
        tap(app.buttons["Library"])
        shot("Library")
        tap(app.buttons["library-goblet"])
        XCTAssertTrue(app.staticTexts["Goblet squat"].waitForExistence(timeout:5))
        shot("Technique")
        tap(app.buttons["Done"])
        tap(app.buttons["Routines"])
        shot("Routines")
        tap(app.buttons["New routine"])
        let name = app.textFields["Routine name"]
        tap(name)
        name.typeText("Mat work")
        tap(app.buttons["Tue"])
        tap(app.buttons["Add exercise"])
        tap(app.buttons["library-goblet"])
        shot("Builder")
        tap(app.buttons["Save"])
        let made = app.buttons["routine-Mat work"]
        XCTAssertTrue(made.waitForExistence(timeout:6))
        app.terminate()
        launch(false)
        tap(app.buttons["Routines"])
        XCTAssertTrue(made.waitForExistence(timeout:6))
    }

    func testPairAndRest() {
        launch()
        tap(app.buttons["Routines"])
        tap(app.buttons["routine-Strength & Stability"])
        tap(app.buttons["target-walk"])
        tap(app.buttons["supersetPicker"])
        tap(app.buttons["Dead bug"])
        tap(app.buttons["Apply"])
        tap(app.buttons["Save"])
        tap(app.buttons["Today"])
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["set-0"])
        tap(app.buttons["nextExercise"])
        XCTAssertTrue(app.staticTexts["Dead bug"].waitForExistence(timeout:5))
        tap(app.buttons["restOptions"])
        tap(app.buttons["startBreak"])
        tap(app.buttons["Pause rest"])
        tap(app.buttons["Add 15 seconds"])
        tap(app.buttons["Save for later"])
        app.terminate()
        launch(false)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["Resume rest"])
        tap(app.buttons["Skip"])
    }

    /// Average screen brightness, from 0 (black) to 1 (white).
    func brightness() throws -> Double {
        let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let side = 24
        let context = try XCTUnwrap(CGContext(data:nil,width:side,height:side,bitsPerComponent:8,bytesPerRow:side,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue))
        context.interpolationQuality = .high
        context.draw(image,in:CGRect(x:0,y:0,width:side,height:side))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to:UInt8.self)
        return (0..<side*side).reduce(0.0) { $0 + Double(pixels[$1]) } / Double(side*side*255)
    }
    func choose(_ appearance: String) {
        tap(app.buttons["appearancePicker"])
        tap(app.buttons[appearance])
    }

    func testDarkAppearance() throws {
        launch()
        tap(app.buttons["Settings"])
        choose("Dark")
        shot("DarkSettings")
        // Settings is a sheet, so this also checks that open sheets change.
        XCTAssertLessThan(try brightness(),0.4)
        tap(app.buttons["Done"])
        shot("DarkToday")
        XCTAssertLessThan(try brightness(),0.45)
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        tap(app.buttons["set-0"])
        shot("DarkWorkout")
        XCTAssertLessThan(try brightness(),0.45)
        tap(app.buttons["finishWorkout"])
        tap(app.buttons["Save workout"])
        XCTAssertTrue(app.staticTexts["workoutSaved"].waitForExistence(timeout:6))
        shot("Finish")
        tap(app.buttons["leaveFinish"])
        XCTAssertTrue(app.buttons["savedWorkout"].waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["finishWorkout"].waitForNonExistence(timeout:6))
        shot("DarkCalendar")
        XCTAssertLessThan(try brightness(),0.4)
        tap(app.buttons["Progress"])
        XCTAssertTrue(app.staticTexts["Weekly weight plan"].waitForExistence(timeout:5))
        shot("DarkProgress")
        XCTAssertLessThan(try brightness(),0.45)
        tap(app.buttons["Routines"])
        shot("DarkRoutines")
        app.terminate()
        launch(false)
        shot("DarkAfterRelaunch")
        XCTAssertLessThan(try brightness(),0.45)
        tap(app.buttons["Settings"])
        choose("Light")
        shot("LightSettings")
        XCTAssertGreaterThan(try brightness(),0.6)
        choose("Automatic")
        tap(app.buttons["Done"])
    }

    func testColoursAndFonts() throws {
        launch()
        shot("RoseToday")
        tap(app.buttons["Settings"])
        tap(app.buttons["lookSettings"])
        tap(app.buttons["theme-Sky"])
        XCTAssertTrue(app.buttons["theme-Sky"].isSelected)
        tap(app.buttons["textFont"])
        tap(app.buttons["Rounded"])
        tap(app.buttons["headingFont"])
        tap(app.buttons["Match the text"])
        app.swipeUp()
        tap(app.buttons["Largest"])
        shot("SkyLook")
        app.navigationBars.buttons.firstMatch.tap()
        shot("SkySettings")
        tap(app.buttons["Done"])
        shot("SkyToday")
        for tab in ["Routines","Library","Calendar","Progress"] {
            tap(app.buttons[tab])
            shot("Sky" + tab)
        }
        tap(app.buttons["Today"])
        tap(app.buttons["startWorkout"])
        shot("SkyWorkout")
        app.terminate()
        launch(false)
        shot("SkyAfterRelaunch")
        tap(app.buttons["Settings"])
        tap(app.buttons["lookSettings"])
        XCTAssertTrue(app.buttons["theme-Sky"].isSelected)
        app.swipeUp()
        tap(app.buttons["Back to the original look"])
        app.swipeDown()
        XCTAssertTrue(app.buttons["theme-Rose"].isSelected)
        shot("RoseAgain")
    }

    func testDancer() {
        launch()
        shot("DancerToday")
        tap(app.buttons["My dancer"])
        shot("DancerHair")
        tap(app.buttons["Style-Buns"])
        XCTAssertTrue(app.buttons["Style-Buns"].isSelected)
        for part in ["Face","Eyes","Extras"] {
            tap(app.buttons[part])
            shot("Dancer" + part)
        }
        tap(app.buttons["Clothes"])
        tap(app.buttons["Outfit-Tutu"].firstMatch)
        shot("DancerClothes")
        tap(app.buttons["Done"])
        XCTAssertTrue(app.buttons["surpriseDancer"].waitForNonExistence(timeout:6))
        shot("DancerChanged")
        app.terminate()
        launch(false)
        tap(app.buttons["Settings"])
        tap(app.buttons["dancerSettings"])
        XCTAssertTrue(app.buttons["Style-Buns"].waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["Style-Buns"].isSelected)
        tap(app.buttons["surpriseDancer"])
        shot("DancerSurprise")
    }

    /// Figures for every exercise scroll past, for a look at the drawings and the speed.
    func testDancerLibrary() {
        launch()
        tap(app.buttons["Library"])
        for page in 1...8 {
            shot("Library\(page)")
            app.swipeUp()
        }
        tap(app.buttons["Calendar"])
        shot("RestDay")
    }

    func testTablet() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        XCUIDevice.shared.orientation = .portrait
        launch()
        shot("Portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        shot("Landscape")
        tap(app.buttons["Switch routine"])
        tap(app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Strength & Stability,")).firstMatch)
        tap(app.buttons["startWorkout"])
        XCTAssertTrue(app.buttons["workoutList"].waitForExistence(timeout:5))
        shot("TabletWorkout")
        tap(app.buttons["workoutList"])
        tap(app.buttons["jump-goblet"])
        tap(app.buttons["Exercise guide"])
        shot("TabletGuide")
        tap(app.buttons["Done"])
        XCUIDevice.shared.orientation = .portrait
    }
    func testAutomaticBackupChoice() {
        launch()
        app.buttons["Settings"].firstMatch.tap()
        let choose = app.buttons["autoBackup"].firstMatch
        for _ in 0..<7 where !choose.isHittable { app.swipeUp() }
        choose.tap()
        sleep(4)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Folder picker"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
