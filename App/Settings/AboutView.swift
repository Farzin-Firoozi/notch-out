import SwiftUI

struct AboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
            Text("Notch Out").font(.title2.bold())
            Text("Look out for your eyes, with Notch Out.")
            Text("Version \(version)").foregroundStyle(.secondary)
            Link("GitHub", destination: URL(string: "https://github.com/Farzin-Firoozi/notch-out")!)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}
