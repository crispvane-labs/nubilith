import AppKit
import SwiftUI

struct ShortcutMappingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var appState: AppState

    @State private var recordingAction: ShortcutAction?
    @State private var keyMonitor: Any?
    @State private var validationMessage: String?

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Shortcut Mapping")
                    .font(MonochromeTypography.headline)
                Spacer()
                if !appState.shortcutBindings.isEmpty {
                    MonochromeButton("Clear All Shortcuts") {
                        stopRecording()
                        appState.clearAllShortcuts()
                        validationMessage = nil
                    }
                }
            }

            Text("All custom app shortcuts are unassigned by default. Click Assign Shortcut on any action, then press a key combination with ⌘, ⌥, or ⌃ (press Esc to cancel). Assignments are saved automatically.")
                .font(MonochromeTypography.body)
                .fixedSize(horizontal: false, vertical: true)

            if let validationMessage {
                Text(validationMessage)
                    .font(MonochromeTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(AlternatingDottedBorder(cornerRadius: 8, lineWidth: 2))
            }

            VStack(alignment: .leading, spacing: 12) {
                ForEach(ShortcutAction.allCases) { action in
                    let isRecording = recordingAction == action
                    let binding = appState.shortcutBinding(for: action)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(action.title)
                                .font(MonochromeTypography.bodyBold)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(binding.map { "Assigned: \($0.displayString)" } ?? "Unassigned")
                                .font(MonochromeTypography.body)
                        }

                        Spacer(minLength: 12)

                        MonochromeButton(
                            isRecording ? "Press Key Combo (Esc to Cancel)" : "Assign Shortcut",
                            isSelected: isRecording
                        ) {
                            if isRecording {
                                stopRecording()
                            } else {
                                startRecording(for: action)
                            }
                        }

                        if binding != nil {
                            MonochromeButton("Clear") {
                                stopRecording()
                                appState.setShortcut(nil, for: action)
                                validationMessage = nil
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(palette.border, lineWidth: 1.5)
                    )
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording(for action: ShortcutAction) {
        stopRecording()
        validationMessage = nil
        recordingAction = action

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Esc cancels recording
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }

            let flags = event.modifierFlags.intersection([.command, .option, .shift, .control])
            let hasPrimaryModifier = flags.contains(.command) || flags.contains(.option) || flags.contains(.control)
            guard hasPrimaryModifier else {
                validationMessage = "Include at least one modifier key (⌘ Command, ⌥ Option, or ⌃ Control) with your shortcut."
                return nil
            }

            guard let chars = event.charactersIgnoringModifiers?.lowercased(),
                  chars.count == 1,
                  let scalar = chars.unicodeScalars.first,
                  CharacterSet.alphanumerics.contains(scalar) else {
                validationMessage = "Press a letter or number key along with ⌘, ⌥, or ⌃."
                return nil
            }

            let candidate = ShortcutBinding(
                key: chars,
                command: flags.contains(.command),
                option: flags.contains(.option),
                shift: flags.contains(.shift),
                control: flags.contains(.control)
            )

            // Reserve macOS system Quit / Close / Hide / Copy / Paste / Undo combos
            if candidate.command && !candidate.option && !candidate.control && !candidate.shift
                && ["q", "w", "h", "m", "c", "v", "x", "z", "a"].contains(candidate.key) {
                validationMessage = "\(candidate.displayString) is reserved by macOS system menus. Choose a different combination."
                return nil
            }

            if let conflict = appState.actionConflicting(with: candidate, excluding: action) {
                validationMessage = "\(candidate.displayString) is already assigned to \"\(conflict.title)\". Clear it first or choose another combination."
                return nil
            }

            appState.setShortcut(candidate, for: action)
            validationMessage = nil
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        recordingAction = nil
    }
}
