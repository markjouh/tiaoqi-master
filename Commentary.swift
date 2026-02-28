import Foundation

enum Commentary {

    // MARK: - Good

    static func gettingBetter(turnNumber: Int) -> String {
        if turnNumber >= 15 {
            return pick(
                "Okay, now I'm paying attention.",
                "You warmed up slow, but you're here now.",
                "There it is. I knew you had it in you.",
                "Something just clicked, didn't it?")
        }
        return pick(
            "You're starting to see the board.",
            "That was a real move. Not a guess — a move.",
            "You're picking this up fast.",
            "I felt that one. Keep going.")
    }

    static func longChain(hopCount: Int, forwardProgress: Int) -> String {
        if hopCount >= 5 {
            if forwardProgress >= 4 {
                return pick(
                    "That chain just crossed half the board.",
                    "I don't even think I could've found that path.",
                    "You flew. That's the only word for it.",
                    "I need a moment after that one.")
            }
            return pick(
                "That was a long chain. You planned that, didn't you?",
                "Beautiful chain. I'm reluctantly impressed.",
                "You've been thinking ahead. I can tell.",
                "How did you even see that path?")
        }
        if hopCount >= 4 {
            if forwardProgress >= 3 {
                return pick(
                    "Four hops and every one moved you forward. No waste.",
                    "That chain covered real ground.",
                    "Straight through the middle. Bold and clean.")
            }
            return pick(
                "Four hops. That path wasn't obvious, either.",
                "I blinked and you were four spaces away.",
                "You're getting comfortable chaining these together.",
                "Four in a row. You saw that before you started, right?")
        }
        // hopCount == 3
        if forwardProgress >= 3 {
            return pick(
                "Three clean hops, all forward.",
                "Every hop counted there. Nice.",
                "That chain covered real ground.")
        }
        if forwardProgress <= 0 {
            return pick(
                "That chain looked good, but check where you ended up.",
                "A lot of hopping to stay in the same spot.",
                "Sometimes a shorter path gets you further.",
                "The scenic route. Nice view at least?")
        }
        return pick(
            "Nice chain.",
            "You're getting the hang of hopping.",
            "Three in a row. Smooth.",
            "You saw that path before you started, didn't you?")
    }

    static func longHop(turnsSinceLast: Int) -> String {
        if turnsSinceLast >= 7 {
            return pick(
                "There it is! I was wondering when you'd spot one.",
                "It's been a while since you made a big hop. Welcome back.",
                "One hop just made up for a lot of small steps.",
                "That's what I've been waiting for you to see.")
        }
        return pick(
            "Now that's a hop.",
            "You flew right over the crowd.",
            "Why take five steps when one hop does it?",
            "That's the kind of hop that changes a game.",
            "Big hops like that are how you catch up.")
    }

    static func settingUpHop(setupsGained: Int) -> String {
        if setupsGained >= 2 {
            return pick(
                "That move opened up more than one path. Clever.",
                "One little step with a lot of follow-up. I see you.",
                "Suddenly you have options. Nice setup.")
        }
        return pick(
            "That piece isn't done yet, is it?",
            "Innocent-looking move. I know better.",
            "You're lining something up. I can feel it.",
            "That wasn't just a move. That was a setup.",
            "Quiet moves like that are the dangerous ones.")
    }

    static func destroyedSetup(setupsLost: Int) -> String {
        if setupsLost >= 2 {
            return pick(
                "You just blocked two of my shortcuts at once.",
                "I had plans through there. Had.",
                "Well, there go my options.")
        }
        return pick(
            "I had a hop lined up right there. You saw that, didn't you?",
            "That was going to be a nice shortcut. Was.",
            "Of all the spaces on the board, you found mine.",
            "Well spotted. That was my runway.",
            "You landed right in my way. On purpose, I bet.")
    }

    // MARK: - Bad

    static func longHopHint() -> String {
        pick(
            "Have you tried hopping over a bigger gap?",
            "There might be a longer hop hiding on the board.",
            "Small steps work, but look for the big jumps too.",
            "One of your pieces might be able to leap further than you think.",
            "Look around. There's a hop worth finding.")
    }

    static func notMovingForward(wentBackward: Bool) -> String {
        if wentBackward {
            return pick(
                "That piece moved further from the goal.",
                "My corner is the other way.",
                "Going backwards can work, but make sure it's on purpose.",
                "That one drifted the wrong direction.")
        }
        return pick(
            "That was more sideways than forward.",
            "Try to move toward my side when you can.",
            "Sideways keeps you busy but doesn't close the gap.",
            "Forward moves are usually worth more than lateral ones.")
    }

    // MARK: - Neutral / Environmental

    static func takeYourTime(turnNumber: Int) -> String {
        if turnNumber <= 3 {
            return pick(
                "Take your time. The opening matters.",
                "No rush. Feel out the board first.",
                "The first few moves are worth thinking about.")
        }
        return pick(
            "Take your time.",
            "I'll wait. Plan something good.",
            "No rush. Good moves are worth the wait.",
            "Whenever you're ready.")
    }

    static func cantSwitchWhileHopping() -> String {
        pick(
            "You're still mid-hop. Hold the piece when you're done.",
            "Finish this chain first, or hold down to stop.",
            "Still hopping — hold your piece to end the turn.",
            "You can stop the chain anytime. Just hold the piece down.")
    }

    static func notYourPiece() -> String {
        pick(
            "That one's mine.",
            "Those are my pieces. Yours are the other color.",
            "Wrong side! Try tapping one of yours.",
            "That's one of mine. You want the other color.")
    }

    static func indecisive(selectionCount: Int) -> String {
        if selectionCount >= 6 {
            return pick(
                "You've looked at a lot of pieces. Any one of them could work.",
                "Sometimes the first instinct is the right one.",
                "Want a hint? Just pick whichever feels right.",
                "There's no wrong choice here. Just go for it.")
        }
        return pick(
            "Still deciding? Take your time.",
            "Any of those pieces would work, honestly.",
            "Go with your gut. You can't really go wrong.",
            "Sometimes it helps to just pick one and see what opens up.")
    }

    static func circularChain(hopCount: Int, extraHops: Int) -> String {
        if extraHops >= 5 {
            return pick(
                "That was a big loop. You ended up close to where you started.",
                "Long chain, but check where you landed.",
                "All those hops and you're almost back where you began.",
                "That was fun to watch, but there might've been a shorter way.")
        }
        return pick(
            "That chain looped around a bit. There might be a straighter path.",
            "You ended up pretty close to where you started.",
            "The scenic route. Try to aim further forward next time.",
            "Sometimes a shorter chain gets you further.")
    }

    // MARK: - Helpers

    private static func pick(_ options: String...) -> String {
        options.randomElement()!
    }

    static func oneIn(_ n: Int) -> Bool {
        Int.random(in: 0..<n) == 0
    }
}
