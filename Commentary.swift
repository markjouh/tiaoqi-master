import Foundation

enum Commentary {
    /// CPU reacts to the player's move. Returns nil for unremarkable moves.
    static func cpuReaction(rank: Int, totalMoves: Int,
                            hopCount: Int, wasAdjacent: Bool,
                            distance: Int) -> String? {
        let q = quality(rank: rank, total: totalMoves)
        let bigStride = hopCount == 1 && distance >= 6

        switch q {
        case .best:
            if hopCount >= 3 {
                return pick(
                    "Oh wow.", "What a chain.", "Okay, I see you.",
                    "You've been practicing.", "Didn't see that coming.",
                    "Well then.", "Show-off.", "Alright alright alright.",
                    "Where'd that come from?", "You planned that.",
                    "Excuse me?", "That was disgusting.",
                    "Relax.", "You're not serious.")
            }
            if bigStride {
                return pick(
                    "In one jump?", "All the way there.",
                    "That's a leap.", "That reach though.",
                    "Cleared half the board.", "One hop. Wow.",
                    "Didn't even need a chain.", "Just soared.",
                    "Skipped right over.", "From way back there?")
            }
            if wasAdjacent {
                return pick(
                    "Sneaky.", "You're cooking something.",
                    "Setting something up.", "Quiet but dangerous.",
                    "I see you.", "Laying a trap?",
                    "Interesting.", "Playing it slow, huh.",
                    "What are you up to.", "Subtle.", "Hmm, okay.",
                    "I don't like where that's going.",
                    "That's gonna be a problem for me.")
            }
            if hopCount >= 2 {
                return pick(
                    "Nice find.", "Sharp.", "You saw that.",
                    "Yep, that's it.", "Can't argue with that.",
                    "Clean.", "Respect.", "Knew you'd find that.",
                    "Mmhm.", "There it is.", "Yeah.",
                    "Good eye.", "That's the one.", "Damn.")
            }
            return nil

        case .terrible:
            if hopCount >= 3 {
                return pick(
                    "Scenic route?", "Where are you going?",
                    "That went sideways.", "All that for that?",
                    "Lost?", "You went in a circle.",
                    "That's... a choice.", "A lot of hopping for nothing.",
                    "Did you mean to do that?", "Going sightseeing?",
                    "That was a journey.", "Wrong direction?")
            }
            return pick(
                "Huh.", "Really?", "Hmm.",
                "Bold.", "You sure?", "Okay then.",
                "I'll allow it.", "Interesting choice.",
                "Gift-wrapped that for me.", "Thanks.",
                "Free real estate.", "I appreciate that.",
                "Works for me.", "No complaints here.",
                "If you say so.", "That helps me, actually.")

        case .poor:
            if hopCount >= 3 {
                return pick(
                    "Bit of a detour.", "Long way around.",
                    "Roundabout.", "There were shorter paths.",
                    "Lots of bouncing.", "That was winding.")
            }
            return nil

        case .good:
            if hopCount >= 3 {
                return pick(
                    "Nice chain.", "Smooth.", "That was slick.",
                    "Good eye.", "Bounced right through.",
                    "Quick.", "Not bad.", "You saw that path.")
            }
            if wasAdjacent {
                return pick(
                    "Setting up.", "I see you.",
                    "Positioning.", "Patient.",
                    "You're up to something.", "Plotting.")
            }
            return nil

        case .decent, .average:
            return nil
        }
    }

    /// CPU comments on its own move. Only speaks up for interesting ones.
    static func cpuComment(hopCount: Int) -> String? {
        if hopCount >= 4 {
            return pick(
                "Ha!", "Did you see that?", "Try topping that.",
                "Thank you.", "Yeah.", "Love when that happens.",
                "Beautiful.", "Chef's kiss.", "Whew.",
                "That felt nice.", "Sorry about that.",
                "I planned that three turns ago.",
                "Don't worry about it.", "Wow, even I'm impressed.")
        }
        if hopCount >= 3 {
            return pick(
                "There we go.", "That opened up.",
                "I'll take it.", "Your move.",
                "Mmhm.", "Just like that.",
                "Easy.", "Smooth.", "That'll work.",
                "Not bad if I say so myself.",
                "Had my eye on that.", "Finally.")
        }
        if hopCount >= 2 {
            return oneIn(3) ? pick(
                "Mm.", "Okay.", "Getting there.",
                "Piece by piece.", "Slow and steady.",
                "Progress.", "Inching along.",
                "One at a time.") : nil
        }
        return nil
    }

    // MARK: Helpers

    private enum Quality: Int, Comparable {
        case best, good, decent, average, poor, terrible
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    private static func quality(rank: Int, total: Int) -> Quality {
        guard total > 0 else { return .average }
        if rank == 0 { return .best }
        let pct = Double(rank) / Double(total)
        if pct <= 0.1 { return .good }
        if pct <= 0.3 { return .decent }
        if pct <= 0.6 { return .average }
        if pct <= 0.85 { return .poor }
        return .terrible
    }

    private static func pick(_ options: String...) -> String {
        options.randomElement()!
    }

    private static func oneIn(_ n: Int) -> Bool {
        Int.random(in: 0..<n) == 0
    }
}
