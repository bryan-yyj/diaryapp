import SwiftUI

/// The pieces of writing on a page being written.
enum PageField: Hashable {
    case lead
    case block(UUID)
}

/// One piece of plain handwriting. From iOS 18 it reports where the cursor is.
struct NoteField: View {
    @Binding var text: String
    let prompt: String
    let lines: Int
    var field: FocusState<PageField?>.Binding
    let target: PageField
    /// The cursor moved, as a UTF-16 offset into the text.
    let onCaret: (Int) -> Void

    var body: some View {
        Group {
            if #available(iOS 18, *) {
                CaretField(text: $text, prompt: prompt, isActive: field.wrappedValue == target, onCaret: onCaret)
            } else {
                TextField("", text: $text, prompt: styledPrompt, axis: .vertical)
            }
        }
        .font(.hand(21))
        .foregroundStyle(Ink.graphite)
        .lineSpacing(5)
        .lineLimit(lines...)
        .focused(field, equals: target)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture { field.wrappedValue = target }
    }

    private var styledPrompt: Text { Text(prompt).foregroundStyle(Ink.pencil) }
}

@available(iOS 18, *)
private struct CaretField: View {
    @Binding var text: String
    let prompt: String
    let isActive: Bool
    let onCaret: (Int) -> Void
    @State private var selection: TextSelection?

    var body: some View {
        TextField("", text: $text, selection: $selection,
                  prompt: Text(prompt).foregroundStyle(Ink.pencil), axis: .vertical)
            .onChange(of: selection) { _, new in
                // Only while writing here: losing the keyboard must not move the remembered spot.
                guard isActive, let new, case .selection(let range) = new.indices,
                      range.lowerBound <= text.endIndex else { return }
                onCaret(range.lowerBound.utf16Offset(in: text))
            }
    }
}
