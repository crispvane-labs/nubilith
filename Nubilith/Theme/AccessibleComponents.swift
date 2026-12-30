import SwiftUI

/// High-contrast monochrome button with four rounded corners and active/clicked `✓ ` prefix.
struct MonochromeButton: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let isSelected: Bool
    let fillWidth: Bool
    let action: () -> Void

    @State private var isMomentarilyClicked = false

    init(
        _ title: String,
        isSelected: Bool = false,
        fillWidth: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.fillWidth = fillWidth
        self.action = action
    }

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    private var showTickAndSelectedStyle: Bool {
        isSelected || isMomentarilyClicked
    }

    private var displayTitle: String {
        guard showTickAndSelectedStyle else { return title }
        if title.hasPrefix("✓") {
            return title
        }
        return "✓ \(title)"
    }

    var body: some View {
        Button {
            isMomentarilyClicked = true
            action()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(280))
                isMomentarilyClicked = false
            }
        } label: {
            Text(displayTitle)
                .font(MonochromeTypography.bodyBold)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(
                    showTickAndSelectedStyle
                        ? palette.buttonSelectedForeground
                        : palette.buttonUnselectedForeground
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxWidth: fillWidth ? .infinity : nil, minHeight: 40)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            showTickAndSelectedStyle
                                ? palette.buttonSelectedBackground
                                : palette.buttonUnselectedBackground
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            showTickAndSelectedStyle ? palette.buttonSelectedBorder : Color.clear,
                            lineWidth: showTickAndSelectedStyle ? 2 : 0
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Top-right monochrome gear toggle button for Settings window visibility.
struct MonochromeGearButton: View {
    @Environment(\.colorScheme) private var colorScheme

    let isSettingsVisible: Bool
    let action: () -> Void

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isSettingsVisible {
                    Text("✓")
                        .font(MonochromeTypography.bodyBold)
                }
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
            }
            .foregroundStyle(
                isSettingsVisible
                    ? palette.buttonSelectedForeground
                    : palette.buttonUnselectedForeground
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minWidth: 44, minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSettingsVisible
                            ? palette.buttonSelectedBackground
                            : palette.buttonUnselectedBackground
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        isSettingsVisible ? palette.buttonSelectedBorder : Color.clear,
                        lineWidth: isSettingsVisible ? 2 : 0
                    )
            )
        }
        .buttonStyle(.plain)
        .help(isSettingsVisible ? "Hide Settings window" : "Show Settings window")
        .accessibilityLabel(isSettingsVisible ? "Hide Settings" : "Open Settings")
    }
}

/// Accessible monochrome textbox whose helper/placeholder text uses `#000000` in Light Mode
/// and `#FFFFFF` in Dark Mode, with optional strict autocomplete suppression.
struct MonochromeTextField: View {
    @Environment(\.colorScheme) private var colorScheme

    let placeholder: String
    @Binding var text: String
    var disableAutocomplete: Bool = false

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(MonochromeTypography.body)
                    .foregroundStyle(palette.foreground)
                    .padding(.horizontal, 12)
                    .allowsHitTesting(false)
            }

            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(MonochromeTypography.body)
                .foregroundStyle(palette.foreground)
                .autocorrectionDisabled(disableAutocomplete)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
        }
        .frame(minHeight: 42)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(palette.background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 1.5)
        )
    }
}

/// Alternating pure black (`#000000`) and pure white (`#FFFFFF`) dotted-line border for high-contrast boxes.
struct AlternatingDottedBorder: View {
    var cornerRadius: CGFloat = 12
    var lineWidth: CGFloat = 2

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    Color.black,
                    style: StrokeStyle(lineWidth: lineWidth, dash: [4, 4], dashPhase: 0)
                )
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    Color.white,
                    style: StrokeStyle(lineWidth: lineWidth, dash: [4, 4], dashPhase: 4)
                )
        }
    }
}

/// Strictly plain AppKit `NSTextField` with ZERO dropdown menu and ZERO autocomplete / text completion
/// (used for the `Planet` textbox where default is `Earth`, case-insensitive).
struct PlainNoAutocompleteTextField: View {
    @Environment(\.colorScheme) private var colorScheme

    let placeholder: String
    @Binding var text: String
    var onSubmit: (() -> Void)? = nil

    private var palette: MonochromePalette {
        MonochromePalette(isDark: colorScheme == .dark)
    }

    var body: some View {
        PlainNSTextFieldRepresentable(
            text: $text,
            placeholder: placeholder,
            isDark: colorScheme == .dark,
            onSubmit: onSubmit
        )
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 42)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(palette.background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 1.5)
        )
    }
}

private struct PlainNSTextFieldRepresentable: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let isDark: Bool
    let onSubmit: (() -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onSubmit: onSubmit)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: 16, weight: .regular)
        field.allowsEditingTextAttributes = false
        field.lineBreakMode = .byTruncatingTail
        field.delegate = context.coordinator
        applyMonochromeStyle(to: field)
        field.stringValue = text
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        applyMonochromeStyle(to: nsView)
    }

    private func applyMonochromeStyle(to field: NSTextField) {
        let fg: NSColor = isDark ? .white : .black
        field.textColor = fg
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: fg,
                .font: NSFont.systemFont(ofSize: 16, weight: .regular)
            ]
        )
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        @Binding var text: String
        let onSubmit: (() -> Void)?

        init(text: Binding<String>, onSubmit: (() -> Void)?) {
            self._text = text
            self.onSubmit = onSubmit
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            if let textView = obj.userInfo?["NSFieldEditor"] as? NSTextView {
                textView.isAutomaticTextCompletionEnabled = false
                textView.isContinuousSpellCheckingEnabled = false
                textView.isAutomaticSpellingCorrectionEnabled = false
                textView.isAutomaticQuoteSubstitutionEnabled = false
                textView.isAutomaticDashSubstitutionEnabled = false
                textView.isAutomaticTextReplacementEnabled = false
            }
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            text = field.stringValue
        }

        func control(
            _ control: NSControl,
            textView: NSTextView,
            completions words: [String],
            forPartialWordRange charRange: NSRange,
            indexOfSelectedItem index: UnsafeMutablePointer<Int>?
        ) -> [String] {
            // Explicitly suppress all autocomplete suggestions.
            return []
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                onSubmit?()
                return true
            }
            return false
        }
    }
}
