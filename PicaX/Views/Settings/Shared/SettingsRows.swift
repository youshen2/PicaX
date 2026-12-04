import SwiftUI

struct SettingsValueRow: View {
    let title: String
    let value: String

    var body: some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        } label: {
            Text(title)
        }
    }
}

struct IntegerSettingsInputRow: View {
    let title: String
    @Binding var value: Int
    var unit: String?
    var lowerBound: Int?
    var upperBound: Int?

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                TextField("", text: $text)
                    .multilineTextAlignment(.trailing)
                    .picaxKeyboardType(.numberPad)
                    .focused($isFocused)
                    .frame(width: 92)
                    .onChange(of: text, perform: filterDigits)
                    .onSubmit(commitEditingValue)

                if let unit {
                    Text(unit)
                        .foregroundStyle(.secondary)
                }
            }
        } label: {
            Text(title)
        }
        #if os(iOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if isFocused {
                    Spacer()
                    Button("完成") {
                        commitEditingValue()
                        isFocused = false
                    }
                }
            }
        }
        #endif
        .onAppear {
            text = "\(bounded(value))"
        }
        .onChange(of: value) { newValue in
            guard !isFocused else { return }
            text = "\(bounded(newValue))"
        }
        .onChange(of: isFocused) { focused in
            guard !focused else { return }
            commitEditingValue()
        }
        .onDisappear {
            if isFocused {
                commitEditingValue()
            }
        }
    }

    private func filterDigits(from newValue: String) {
        let filtered = String(newValue.filter(\.isNumber))
        if filtered != newValue {
            text = filtered
            return
        }
        if let upperBound, let parsed = Int(filtered), parsed > upperBound {
            text = "\(upperBound)"
        }
    }

    private func commitEditingValue() {
        let parsed = Int(text) ?? value
        let nextValue = bounded(parsed)
        if nextValue != value {
            value = nextValue
        }
        let nextText = "\(nextValue)"
        if text != nextText {
            text = nextText
        }
    }

    private func bounded(_ rawValue: Int) -> Int {
        var result = rawValue
        if let lowerBound {
            result = max(result, lowerBound)
        }
        if let upperBound {
            result = min(result, upperBound)
        }
        return result
    }
}
