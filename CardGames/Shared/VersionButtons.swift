// The versions of a game side by side under your cards, with the one being played marked. Shared by Hearts and Whist.
import SwiftUI

struct VersionButtons<Version: Hashable>: View {
    let versions: [Version]
    let chosen: Version
    let title: (Version) -> String
    /// A few words under the buttons about the version being played, or the other one.
    let note: String
    /// What choosing the other version does, for VoiceOver.
    let hint: String
    let choose: (Version) -> Void
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.isSideBySide) private var isSideBySide

    var body: some View {
        let buttons = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(spacing: 6) {
            buttons {
                ForEach(versions, id: \.self) { version in
                    Button(title(version)) { if version != chosen { choose(version) } }
                        .buttonStyle(ChoiceStyle(isChosen: version == chosen))
                        .accessibilityHint(version == chosen ? "" : hint)
                }
            }
            .frame(maxWidth: 340)
            if !isSideBySide { // No height to spare for it on a sideways phone.
                Text(note).font(.caption).multilineTextAlignment(.center)
            }
        }
    }
}
