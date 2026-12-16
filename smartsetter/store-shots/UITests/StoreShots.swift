// Copyright (c) 2015-present Mattermost, Inc. All Rights Reserved.
// See LICENSE.txt for license information.

// SmartSetter: App Store screenshots of the REAL app (installed SmartSetter Chat simulator build),
// driven by XCUITest from outside the app by bundle id. Signs in with a temporary demo account
// (made-up people only) and saves PNGs at the simulator's native size (iPhone 6.9" = 1320x2868,
// iPad 13" = 2064x2752). Never prints the password.
// Env (xcodebuild TEST_RUNNER_ prefix): SHOTS_USER, SHOTS_PASSWORD, SHOTS_OUT (host folder), SHOTS_PREFIX.

import UIKit
import XCTest

final class StoreShots: XCTestCase {
    let env = ProcessInfo.processInfo.environment
    var app: XCUIApplication!
    var out: String { env["SHOTS_OUT"] ?? NSTemporaryDirectory() }
    var prefix: String { env["SHOTS_PREFIX"] ?? "iphone" }

    func shot(_ name: String) {
        sleep(2)
        let png = XCUIScreen.main.screenshot().pngRepresentation
        let att = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        att.name = "\(prefix)-\(name)"
        att.lifetime = .keepAlways
        add(att)
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: "\(out)/\(prefix)-\(name).png"))
        // element tree next to each shot, for debugging the flow (no secrets on screen)
        try? app.debugDescription.write(toFile: "\(out)/\(prefix)-\(name).tree.txt", atomically: true, encoding: .utf8)
    }

    func el(_ idPart: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier CONTAINS %@", idPart)).firstMatch
    }

    func labeled(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    // The login inputs sit inside accessibility wrappers, so XCUITest can't see the focused text field
    // and typeText fails. Put the text on the shared pasteboard instead and use the edit menu's Paste.
    func enter(_ e: XCUIElement, _ text: String, _ tag: String) {
        UIPasteboard.general.string = text
        let at = e.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.6))
        at.tap()
        sleep(2)
        shot("dbg-\(tag)-focus")
        // The edit-menu "Paste" (second tap on the focused empty field, or a long press) works on iPhone and
        // iPad; the iPad keyboard bar's own Paste button did not fill the field.
        let callout = NSPredicate(format: "label == 'Paste' AND NOT (identifier CONTAINS 'assistantPaste')")
        for attempt in 0..<3 {
            if attempt == 0 { at.tap() } else { at.press(forDuration: 1.2) }
            let paste = app.descendants(matching: .any).matching(callout).firstMatch
            if paste.waitForExistence(timeout: 3) {
                paste.tap()
                sleep(1)
                return
            }
        }
        shot("dbg-\(tag)-no-callout")
        let bar = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Paste'")).firstMatch
        if bar.exists { bar.tap(); sleep(1) }
    }

    // iOS offers to save the password after sign-in; that sheet covers the screen.
    func dismissSavePassword() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<4 {
            for host in [app!, springboard] {
                let b = host.buttons["Not Now"]
                if b.exists {
                    b.tap()
                    sleep(1)
                    return
                }
            }
            sleep(2)
        }
    }

    func hit(_ e: XCUIElement) {
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    func back() {
        let b = app.buttons.matching(NSPredicate(format: "identifier CONTAINS[c] 'back'")).firstMatch
        if b.waitForExistence(timeout: 3) {
            hit(b)
        } else {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
            start.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        }
        sleep(2)
    }

    func openChannel(_ name: String) -> Bool {
        let item = el(".channel_item.\(name)")
        if item.waitForExistence(timeout: 10) {
            hit(item)
            sleep(5)
            return true
        }
        let l = labeled(name)
        if l.waitForExistence(timeout: 3) {
            hit(l)
            sleep(5)
            return true
        }
        return false
    }

    func testStoreShots() throws {
        continueAfterFailure = true
        app = XCUIApplication(bundleIdentifier: "io.smartsetter.chat")
        app.launchEnvironment["TZ"] = "America/New_York"
        app.activate()

        // 1. login screen (the app connects to chat.smartsetter.io by itself). The inputs are wrapped:
        // XCUITest sees "Other" elements labelled "Email or Username" / "<icon>, Password".
        let user = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Email or Username'")).firstMatch
        XCTAssertTrue(user.waitForExistence(timeout: 90), "login form")
        sleep(3)
        shot("0-login")

        enter(user, env["SHOTS_USER"] ?? "", "user")
        let pw = app.descendants(matching: .other).matching(NSPredicate(format: "label ENDSWITH 'Password'")).firstMatch
        enter(pw, env["SHOTS_PASSWORD"] ?? "", "password")
        UIPasteboard.general.string = ""
        sleep(1)
        let signIn = el("login_form.signin.button")
        shot("dbg-filled")
        if signIn.exists && signIn.isEnabled {
            signIn.tap()
        } else {
            app.buttons["Log In"].firstMatch.tap()
        }

        // 2. home: channel list
        let sales = el(".channel_item.sales-floor")
        let signedIn = sales.waitForExistence(timeout: 90)
        dismissSavePassword()
        if !signedIn { shot("x-after-sign-in") }
        XCTAssertTrue(signedIn, "channel list after sign-in")
        sleep(6)
        shot("1-channels")

        // 3. a busy channel
        if openChannel("sales-floor") {
            sleep(4)
            shot("2-channel")
            // 4. thread
            let replies = el("reply_count")
            if replies.waitForExistence(timeout: 8) {
                hit(replies)
                sleep(5)
                shot("3-thread")
                back()
            }
            if prefix == "iphone" { back() }
        }
        // 5. checklist channel
        if openChannel("onboarding") {
            sleep(3)
            shot("4-onboarding")
            if prefix == "iphone" { back() }
        }
        // 6. AI assistant DM
        let ai = labeled("SmartSetter AI")
        if ai.waitForExistence(timeout: 5) {
            hit(ai)
            sleep(5)
            shot("5-ai")
            if prefix == "iphone" { back() }
        }
        // 7. general
        if openChannel("town-square") {
            sleep(3)
            shot("6-general")
        }
    }
}
