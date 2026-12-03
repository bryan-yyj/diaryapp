/// Writing prompts bundled in the app so the bubbles work offline.
/// Everyday moments and mixed feelings. Add more here; the editor draws a few at random.
enum Prompts {
    static let library = [
        "What made you stop and take this?",
        "What did this moment feel like?",
        "What would you like to remember about it?",
        "What was on your mind right then?",
        "Who would you show this to?",
        "What's the best part of today so far?",
        "What's something small that made you smile?",
        "What felt hard today?",
        "What are you glad is over?",
        "What are you looking forward to?",
        "What did you notice that nobody else did?",
        "How are you really doing?",
        "What would today's you tell tomorrow's you?",
        "What sounds or smells go with this moment?",
        "What are you proud of, even if it's tiny?",
        "What's confusing you right now?",
        "Who made today a bit better?",
        "What did you need today?",
        "What would you do again?",
        "What would you do differently?",
        "Is this a happy, a sad, or a mixed-up kind of moment?",
        "What do you want to let go of?",
        "What's one thing you're curious about lately?",
        "If this moment had a title, what would it be?"
    ]

    /// A few prompts picked at random, never repeating any in `excluding`.
    static func pick(_ count: Int, excluding: Set<String> = []) -> [String] {
        let pool = library.filter { !excluding.contains($0) }
        let source = pool.count >= count ? pool : library
        return Array(source.shuffled().prefix(count))
    }
}
