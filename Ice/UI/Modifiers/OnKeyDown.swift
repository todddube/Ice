//
//  OnKeyDown.swift
//  Ice
//

import SwiftUI

extension View {
    /// Returns a view that performs the given action when
    /// the specified key is pressed.
    ///
    /// The monitor is app-wide. It only fires for key events in the key
    /// window. Unless `whileEditingText` is `true`, it also never fires
    /// while a text field is being edited there, so that editing keys
    /// (Delete, Return, arrows) keep working in the field.
    func onKeyDown(
        key: KeyCode,
        isEnabled: Bool = true,
        whileEditingText: Bool = false,
        action: @escaping () -> KeyCode.PressResult
    ) -> some View {
        localEventMonitor(mask: .keyDown, isEnabled: isEnabled) { event in
            // Don't take keys from a window that isn't key, or (by default)
            // from a text field being edited.
            if event.keyCode == key.rawValue,
               let window = event.window,
               window.isKeyWindow,
               (whileEditingText || !(window.firstResponder is NSText)) {
                return switch action() {
                case .handled: nil
                case .ignored: event
                }
            }
            return event
        }
    }
}

extension KeyCode {
    /// A result value from a key press action that indicates
    /// whether the action consumed the event.
    enum PressResult {
        /// The action consumed the event, preventing dispatch
        /// from continuing.
        case handled

        /// The action ignored the event, allowing dispatch to
        /// continue.
        case ignored
    }
}
