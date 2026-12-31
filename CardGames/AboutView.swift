// The About page: version, how to get help, privacy, licence and the optional tips. Opened from the home screen.
import SwiftUI

/// Contact details and links. They must match README.md, SUPPORT.md and PRIVACY.md.
enum AppInfo {
    static let supportEmail = "mahoneyclanapps+mycardgames@gmail.com"
    static let sourceCode = "https://github.com/Mahoneyclan/my-card-games"
    static let privacyPolicy = "\(sourceCode)/blob/main/PRIVACY.md"

    /// "1.0 (1)": the version and build number.
    static var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}

struct AboutView: View {
    let tips: TipStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Version", value: AppInfo.version)
                }
                Section("Get help") {
                    link("Email me", "mailto:\(AppInfo.supportEmail)")
                    // Shown in full as well, for anyone without a mail app set up.
                    Text(verbatim: AppInfo.supportEmail).textSelection(.enabled)
                        .lineLimit(1).minimumScaleFactor(0.25) // On two lines it gains a hyphen that isn't in the address.
                    Text("I'm a novice developer and make this app as a hobby, in my spare time. I'm happy to help and I read every message, but replies and fixes may take a while, and some problems may be beyond what I can fix.")
                }
                Section("Privacy") {
                    Text("Your games and scores are saved on this device. The app doesn't collect anything. It only goes online to ask Apple about the optional tips.")
                    link("Privacy policy", AppInfo.privacyPolicy)
                }
                Section("Licence") {
                    Text("My Card Games is free software under the GNU General Public License v3.0. It comes with no warranty.")
                    link("Source code", AppInfo.sourceCode)
                }
                CoffeeSection(store: tips)
            }
            .task { await tips.load() }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    @ViewBuilder private func link(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) { Link(title, destination: url) }
    }
}
