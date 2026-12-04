import SwiftUI

extension View {
    @ViewBuilder
    func picaxOnChange<Value: Equatable>(
        of value: Value,
        perform action: @escaping (_ oldValue: Value, _ newValue: Value) -> Void
    ) -> some View {
        if #available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *) {
            onChange(of: value) { oldValue, newValue in
                guard oldValue != newValue else { return }
                action(oldValue, newValue)
            }
        } else {
            modifier(PicaxLegacyOnChangeModifier(value: value, action: action))
        }
    }
}

private struct PicaxLegacyOnChangeModifier<Value: Equatable>: ViewModifier {
    let value: Value
    let action: (_ oldValue: Value, _ newValue: Value) -> Void
    @State private var previousValue: Value

    init(value: Value, action: @escaping (_ oldValue: Value, _ newValue: Value) -> Void) {
        self.value = value
        self.action = action
        _previousValue = State(initialValue: value)
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: value) { newValue in
                let oldValue = previousValue
                previousValue = newValue
                guard oldValue != newValue else { return }
                action(oldValue, newValue)
            }
    }
}
