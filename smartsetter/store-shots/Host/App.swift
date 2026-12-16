// Copyright (c) 2015-present Mattermost, Inc. All Rights Reserved.
// See LICENSE.txt for license information.

// SmartSetter: empty host app for the screenshot UI test (the test drives io.smartsetter.chat).
import SwiftUI

@main
struct ShotsHostApp: App {
    var body: some Scene {
        WindowGroup { Text("store shots host") }
    }
}
