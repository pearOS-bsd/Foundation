// A SwiftUI program that shows what AttributedString and the Foundation attribute scope give Text: run it with
// Apple's frameworks and with ours and compare the windows.
//   swiftc -parse-as-library attributed_window.swift -o attributed_window
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main struct AttributedWindow: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate

    var styled: AttributedString {
        var s = AttributedString("Hello from AttributedString: bold, italic, code, a link")
        s[s.range(of: "bold")!].inlinePresentationIntent = .stronglyEmphasized
        s[s.range(of: "italic")!].inlinePresentationIntent = .emphasized
        s[s.range(of: "code")!].inlinePresentationIntent = .code
        s[s.range(of: "link")!].link = URL(string: "https://pearos.xyz")
        s[s.range(of: "Hello")!].foregroundColor = .red
        return s
    }

    var body: some Scene {
        WindowGroup("Attributed") {
            VStack(spacing: 12) {
                Text(styled)
                Text("Markdown in a literal: **bold** and *italic*")
                Text("\(styled.runs.count) runs")
            }
            .padding(30)
            .frame(width: 460, height: 160)
        }
    }
}
