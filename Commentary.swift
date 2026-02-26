import Foundation

enum Commentary {

    // MARK: - Good

    static func gettingBetter(turnNumber: Int) -> String {
        if turnNumber >= 15 {
            return pick(
                "Took you \(turnNumber) turns to warm up, but okay, I see you now.",
                "Where was this player \(turnNumber) turns ago?",
                "So you were just sandbagging the first \(turnNumber - 5) turns?",
                "Late bloomer. \(turnNumber) turns in and now you're dangerous.")
        }
        return pick(
            "Wait, that was actually smart.",
            "Okay, you're learning faster than I expected.",
            "Your early moves had me worried. Not anymore.",
            "You just leveled up. I felt that one.",
            "Starting to see the board, huh?")
    }

    static func longChain(hopCount: Int, forwardProgress: Int) -> String {
        if hopCount >= 5 {
            if forwardProgress >= 4 {
                return pick(
                    "\(hopCount) hops, \(forwardProgress) rows deep. I need a moment.",
                    "A \(hopCount)-hop chain that gained \(forwardProgress) rows. I'm in trouble.",
                    "\(hopCount) hops straight into my territory. Wow.",
                    "You just covered \(forwardProgress) rows in one turn. Teach me.")
            }
            return pick(
                "\(hopCount) hops? Were you saving that?",
                "I watched you hop \(hopCount) times and I still don't know how.",
                "That \(hopCount)-hop chain was beautiful. Reluctantly impressed.",
                "Okay, \(hopCount) hops. You've been thinking ahead.")
        }
        if hopCount >= 4 {
            if forwardProgress >= 3 {
                return pick(
                    "Four hops, \(forwardProgress) rows closer. That's a statement.",
                    "You just covered \(forwardProgress) rows in four hops. Wow.",
                    "Four hops and \(forwardProgress) rows of progress. Respect.")
            }
            return pick(
                "Four-hop chain. You're getting comfortable with these.",
                "I blinked and you hopped four times.",
                "Four hops. That path wasn't obvious, either.",
                "You chained four together. I'm paying attention now.")
        }
        // hopCount == 3
        if forwardProgress >= 3 {
            return pick(
                "Three hops, \(forwardProgress) rows gained. Every one counted.",
                "Three clean hops, all forward. No waste.",
                "That three-hop chain covered real ground.")
        }
        if forwardProgress <= 0 {
            return pick(
                "Three hops to end up right there?",
                "That chain looked impressive until I saw where you landed.",
                "Three hops and you're no closer. The scenic route?",
                "A lot of hopping for a lateral move.")
        }
        return pick(
            "Three-hop chain. You're getting the hang of these.",
            "Nice triple hop.",
            "Three in a row. You saw that path before you started, didn't you?",
            "Clean three-hop chain.")
    }

    static func longHop(turnsSinceLast: Int) -> String {
        if turnsSinceLast >= 7 {
            return pick(
                "It's been \(turnsSinceLast) turns since your last big hop. Welcome back.",
                "\(turnsSinceLast) turns of small steps and then that. Worth the wait.",
                "I was starting to miss the long hops. \(turnsSinceLast) turns!",
                "One big hop just made up for \(turnsSinceLast) turns of stepping.")
        }
        return pick(
            "Now that's a hop.",
            "One hop, maximum distance. Love to see it.",
            "You flew right over the crowd.",
            "Why take five steps when one hop does it?",
            "That's the kind of hop that wins games.")
    }

    static func settingUpHop(setupsGained: Int) -> String {
        if setupsGained >= 2 {
            return pick(
                "That move opened up \(setupsGained) different long hops. Clever.",
                "\(setupsGained) new runways from one little step. I see you.",
                "One move and suddenly you have \(setupsGained) big hops waiting.")
        }
        return pick(
            "I see what that move is really about. Setting up a big hop.",
            "That piece isn't done yet, is it? You're building a runway.",
            "Innocent-looking move. I know better.",
            "You're lining something up. I can feel it.",
            "That wasn't a move. That was the first half of a move.",
            "Subtle. But I see the long hop you're creating.")
    }

    static func destroyedSetup(setupsLost: Int) -> String {
        if setupsLost >= 2 {
            return pick(
                "That landed on \(setupsLost) of my setups at once. Well played.",
                "I had \(setupsLost) long hops planned through there. Had.",
                "\(setupsLost) of my shortcuts, gone. One move. Impressive.")
        }
        return pick(
            "I had a hop lined up right there. You saw that, didn't you?",
            "You landed in my runway. Coincidence? I doubt it.",
            "That was going to be a beautiful long hop. Was.",
            "There goes my shortcut. Well spotted.",
            "Of all the spaces on the board, you found my launch pad.",
            "I was saving that gap. Guess not anymore.")
    }

    // MARK: - Bad

    static func longHopHint() -> String {
        pick(
            "You can hop further than one space, you know.",
            "There's a big hop available if you look for it.",
            "One of your pieces can hop a huge gap right now.",
            "Small steps work, but there's a long hop on the board.",
            "Don't overlook the long hops. There's one waiting.",
            "Look for the long hops. They're game-changers.")
    }

    static func notMovingForward(wentBackward: Bool) -> String {
        if wentBackward {
            return pick(
                "That piece just moved further from my side.",
                "You're retreating? Bold strategy.",
                "My corner is the other direction.",
                "That piece was closer to the goal before you moved it.")
        }
        return pick(
            "That was more of a sidestep than a move forward.",
            "You rearranged the furniture but didn't move in.",
            "Sideways keeps you busy but doesn't close the gap.",
            "Lateral moves like that let me pull ahead.")
    }

    // MARK: - Neutral / Environmental

    static func takeYourTime(turnNumber: Int) -> String {
        if turnNumber <= 3 {
            return pick(
                "Take your time. The opening matters.",
                "No rush. Figure out the board first.",
                "The first few turns are worth thinking about.")
        }
        return pick(
            "Take your time. I'm not going anywhere.",
            "Still thinking? Must be a tough board.",
            "I'll wait. Plan something good.",
            "No rush. Good moves are worth the wait.",
            "Whenever you're ready. I've got all day.")
    }

    static func cantSwitchWhileHopping() -> String {
        pick(
            "You're mid-chain. Finish hopping or hold to stop.",
            "Can't switch pieces in the middle of a chain.",
            "Still hopping. Hold the piece down to end your turn.",
            "Finish this chain first, then pick a new piece.",
            "Hold down on your piece to end the turn early.")
    }

    static func notYourPiece() -> String {
        pick(
            "That's mine. You can't move my pieces.",
            "Nice try, but those are my pieces.",
            "Wrong color. Yours are the other ones.",
            "I'll handle my own pieces, thanks.",
            "That one's mine. Yours are the other color.")
    }

    static func indecisive(selectionCount: Int) -> String {
        if selectionCount >= 6 {
            return pick(
                "\(selectionCount) pieces and counting. At some point you have to commit.",
                "You've auditioned \(selectionCount) pieces for this turn.",
                "That's \(selectionCount) different pieces now. Want me to pick?",
                "Take your time, but \(selectionCount) is a lot of options.")
        }
        return pick(
            "You keep picking up pieces and putting them back.",
            "Any of those pieces would work, honestly.",
            "Pick one and go with it. Trust your gut.",
            "Sometimes the first instinct is the right one.",
            "Every piece you touch is a piece you don't move.")
    }

    static func circularChain(hopCount: Int, extraHops: Int) -> String {
        if extraHops >= 5 {
            return pick(
                "\(hopCount) hops to end up right here. That's commitment.",
                "That was \(extraHops) more hops than you needed. Grand tour.",
                "\(hopCount) hops. You needed \(hopCount - extraHops). But hey, cardio.",
                "I admire the effort. \(hopCount) hops for a very short trip.")
        }
        return pick(
            "That chain went on an adventure and came right back.",
            "\(hopCount) hops to travel what, one space? There's a shortcut.",
            "You took \(extraHops) extra hops. There was a shorter path.",
            "The scenic route. Nice view at least?",
            "That chain covered a lot of ground, just not forward.")
    }

    // MARK: - Helpers

    private static func pick(_ options: String...) -> String {
        options.randomElement()!
    }

    static func oneIn(_ n: Int) -> Bool {
        Int.random(in: 0..<n) == 0
    }
}
