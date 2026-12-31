// The "Shout me a coffee" section at the bottom of About. Hidden when Apple supplies no tips.
import SwiftUI

struct CoffeeSection: View {
    let store: TipStore

    var body: some View {
        if !store.tips.isEmpty {
            Section {
                ForEach(store.tips) { tip in
                    Button { Task { await store.buy(tip) } } label: {
                        HStack {
                            Label(tip.name, systemImage: "cup.and.saucer")
                            Spacer()
                            if store.buying == tip.id { ProgressView() } else { Text(tip.price).monospacedDigit() }
                        }
                        .frame(minHeight: 44)
                    }
                    .disabled(store.buying != nil)
                    .accessibilityLabel("\(tip.name), \(tip.price)")
                }
                if let message = store.message {
                    Label(message, systemImage: store.details == nil ? "heart.fill" : "exclamationmark.triangle")
                    if let details = store.details { DisclosureGroup("Details") { Text(details) } }
                }
            } header: {
                Text("Shout me a coffee")
            } footer: {
                Text("My Card Games is free. If you enjoy it, you can shout me a coffee, which helps cover my developer fees. It's completely optional and unlocks nothing. Thank you!")
            }
        }
    }
}
