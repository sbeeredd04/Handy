import SwiftUI

// A separate app with no Handy code, entitlements, or shared storage.
@main
struct VerificationEditor: App {
    @State private var text = ""

    var body: some Scene {
        WindowGroup {
            TextField("Write here", text: $text)
                .textFieldStyle(.roundedBorder)
                .padding()
                .accessibilityIdentifier("verification.editor")
        }
    }
}
