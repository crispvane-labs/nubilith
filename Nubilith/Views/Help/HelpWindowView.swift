import AppKit
import SwiftUI

struct HelpWindowView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState
    @FocusState private var searchFieldFocused: Bool

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private var parsedHelpQuery: (node: BooleanSearchParser.Node?, error: String?) {
        do {
            return (try BooleanSearchParser.parse(appState.helpSearchQuery), nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    private var filteredTopics: [HelpTopic] {
        let result = parsedHelpQuery
        if result.error != nil { return [] }
        guard let node = result.node else { return HelpTopic.alphabetical }
        return HelpTopic.alphabetical.filter { topic in
            let doc = BooleanSearchDocument(
                fullText: "\(topic.title) \(topic.bodyText)",
                fields: ["title": topic.title]
            )
            return BooleanSearchParser.matches(node: node, document: doc)
        }
    }

    var body: some View {
        let queryState = parsedHelpQuery

        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nubilith Help")
                    .font(MonochromeTypography.title)

                MonochromeTextField(
                    placeholder: "Search Help (AND, OR, NOT, \"phrase\", *, ?)...",
                    text: $appState.helpSearchQuery,
                    disableAutocomplete: true
                )
                .focused($searchFieldFocused)

                if let error = queryState.error {
                    Text(error)
                        .font(MonochromeTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(AlternatingDottedBorder(cornerRadius: 8, lineWidth: 2))
                }
            }
            .padding(20)

            Divider().overlay(palette.border)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 16) {
                    if filteredTopics.isEmpty {
                        Text(queryState.error == nil ? "No Help topics matched your search." : "Fix the Boolean search syntax above to view matching Help topics.")
                            .font(MonochromeTypography.body)
                    } else {
                        FlowTopicBar(
                            topics: filteredTopics,
                            selectedTopic: $appState.selectedHelpTopic
                        )

                        let activeTopic = filteredTopics.contains(appState.selectedHelpTopic)
                            ? appState.selectedHelpTopic
                            : filteredTopics[0]

                        VStack(alignment: .leading, spacing: 14) {
                            Text(activeTopic.title)
                                .font(MonochromeTypography.headline)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(activeTopic.bodyText)
                                .font(MonochromeTypography.body)
                                .fixedSize(horizontal: false, vertical: true)

                            if !activeTopic.links.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(activeTopic.links) { resource in
                                        MonochromeButton(resource.title) {
                                            if let url = URL(string: resource.url) {
                                                NSWorkspace.shared.open(url)
                                            }
                                        }
                                    }
                                }
                            }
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
        .onAppear {
            if appState.helpSearchQuery.isEmpty {
                searchFieldFocused = true
            }
        }
        .onChange(of: appState.helpSearchFocusRequests) { _, _ in
            searchFieldFocused = true
        }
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
