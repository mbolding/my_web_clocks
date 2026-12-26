import AppKit

/// AppKit keeps the pieces an edit takes out, for Undo, still sharing memory with the text they
/// came from. In a text past about 10,000 characters a later edit can then write through to
/// them, so Redo brings back the wrong text or crashes (macOS 26.6). This makes every big
/// piece a separate copy.
enum Pieces {
    /// Has every text storage do so; once is enough. It does nothing if AppKit no longer works this way.
    static let separate: Void = {
        let name = NSSelectorFromString("_undoRedoAttributedSubstringFromRange:")
        guard let kind = object_getClass(NSTextStorage()), let method = class_getInstanceMethod(kind, name) else { return }
        typealias Take = @convention(c) (NSTextStorage, Selector, NSRange) -> NSAttributedString
        let take = unsafeBitCast(method_getImplementation(method), to: Take.self)
        let copy: @convention(block) (NSTextStorage, NSRange) -> NSAttributedString = { storage, range in
            let piece = take(storage, name, range)
            guard piece.length > 1000 else { return piece }
            let own = NSMutableAttributedString(string: Pieces.copy(of: piece.string as NSString) as String)
            piece.enumerateAttributes(in: NSRange(location: 0, length: piece.length)) { attributes, at, _ in own.setAttributes(attributes, range: at) }
            return own
        }
        class_replaceMethod(kind, name, imp_implementationWithBlock(copy), method_getTypeEncoding(method))
    }()

    /// A copy of a text that shares nothing with it, which `copy()` doesn't promise.
    static func copy(of text: NSString) -> NSString {
        var letters = [unichar](repeating: 0, count: text.length)
        text.getCharacters(&letters, range: NSRange(location: 0, length: letters.count))
        return NSString(characters: letters, length: letters.count)
    }
}
