import SwiftUI

struct HelpWindowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private var filteredTopics: [HelpTopic] {
        let query = appState.helpSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return HelpTopic.alphabetical }
        return HelpTopic.alphabetical.filter { topic in
            topic.title.lowercased().contains(query) || topic.bodyText.lowercased().contains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nubilith Help")
                    .font(MonochromeTypography.title)

                MonochromeTextField(
                    placeholder: "Search Help topics...",
                    text: $appState.helpSearchQuery
                )
            }
            .padding(20)

            Divider().overlay(palette.border)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 16) {
                    if filteredTopics.isEmpty {
                        Text("No Help topics matched your search.")
                            .font(MonochromeTypography.body)
                    } else {
                        FlowTopicBar(
                            topics: filteredTopics,
                            selectedTopic: $appState.selectedHelpTopic
                        )

                        let activeTopic = filteredTopics.contains(appState.selectedHelpTopic)
                            ? appState.selectedHelpTopic
                            : filteredTopics[0]

                        VStack(alignment: .leading, spacing: 12) {
                            Text(activeTopic.title)
                                .font(MonochromeTypography.headline)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(activeTopic.bodyText)
                                .font(MonochromeTypography.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(palette.border, lineWidth: 2)
                        )
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
    }
}

private struct FlowTopicBar: View {
    let topics: [HelpTopic]
    @Binding var selectedTopic: HelpTopic

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(topics) { topic in
                MonochromeButton(
                    topic.title,
                    isSelected: selectedTopic == topic,
                    fillWidth: true
                ) {
                    selectedTopic = topic
                }
            }
        }
    }
}
