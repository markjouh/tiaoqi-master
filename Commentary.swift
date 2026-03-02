import Foundation

enum Commentary {

    // MARK: - Good

    static func gettingBetter(turnNumber: Int) -> String {
        if turnNumber >= 15 {
            return pick(
                "Okay, now I'm paying attention.",
                "You warmed up slow, but you're here now.",
                "There it is. I knew you had it in you.",
                "Something just clicked, didn't it?",
                "Oh, so now you're serious.",
                "Late bloomer. I respect that.",
                "I was starting to get comfortable. Not anymore.",
                "Alright, who taught you that?",
                "Your moves are getting sharper. I can feel the difference.",
                "You're not the same player you were ten turns ago.",
                "You've leveled up. I'm going to have to try harder.",
                "Okay, the gloves are off. You're playing for real now.")
        }
        return pick(
            "You're starting to see the board.",
            "That was a real move. Not a guess, a real move.",
            "You're picking this up fast.",
            "I felt that one. Keep going.",
            "Quick learner. I should be worried.",
            "You're finding your rhythm already.",
            "Okay, you might actually be good at this.",
            "Most people don't play like that this early.",
            "Your moves are getting smarter. I can tell.",
            "You're improving with every turn. Watch out, me.",
            "See? You've got an eye for this.",
            "Getting stronger every move. Keep that up.")
    }

    static func longChain(hopCount: Int, forwardProgress: Int) -> String {
        if hopCount >= 5 {
            if forwardProgress >= 4 {
                return pick(
                    "That chain just crossed half the board.",
                    "I don't even think I could've found that path.",
                    "You flew. That's the only word for it.",
                    "I need a moment after that one.",
                    "That wasn't a move, that was a flight plan.",
                    "I blinked and you were on my side of the board.",
                    "Did you plan that or did the board just open up for you?",
                    "Okay, I'm not even mad. That was beautiful.",
                    "Five hops, all forward. That's textbook domination.",
                    "That chain just rewrote the leaderboard.",
                    "I'm going to be thinking about that chain for a while.")
            }
            return pick(
                "That was a long chain. You planned that, didn't you?",
                "Beautiful chain. I'm reluctantly impressed.",
                "You've been thinking ahead. I can tell.",
                "How did you even see that path?",
                "Five hops. You really committed to that one.",
                "That chain had its own zip code.",
                "I didn't see that path, and I'm the one with the engine.",
                "You saw all of that before your first hop, didn't you?",
                "That chain was ambitious. And it actually worked.",
                "Long chain like that takes vision. Not bad at all.",
                "Five hops strung together. You're getting dangerous.")
        }
        if hopCount >= 4 {
            if forwardProgress >= 3 {
                return pick(
                    "Four hops and every one moved you forward. No waste.",
                    "That chain covered real ground.",
                    "Straight through the middle. Bold and clean.",
                    "Four hops, all business. I like it.",
                    "Every hop pulled its weight there.",
                    "That was surgical. In and out, maximum distance.",
                    "Four forward hops. You knew exactly where you were going.",
                    "That chain was all muscle. No filler.")
            }
            return pick(
                "Four hops. That path wasn't obvious, either.",
                "I blinked and you were four spaces away.",
                "You're getting comfortable chaining these together.",
                "Four in a row. You saw that before you started, right?",
                "Nice sequence. You're reading the board well.",
                "Four hops and you made it look easy.",
                "That chain had some style to it.",
                "You threaded that together nicely.",
                "Four hops. You're getting a feel for the rhythm.",
                "Smooth chain. You barely hesitated.")
        }
        // hopCount == 3
        if forwardProgress >= 3 {
            return pick(
                "Three clean hops, all forward.",
                "Every hop counted there. Nice.",
                "That chain covered real ground.",
                "Three and done. Efficient.",
                "Short chain, big distance. That's how you play.",
                "All three hops pointing the right direction. Smart.",
                "Three hops, straight ahead. That's a strong move.",
                "Tight chain, great distance. Well played.")
        }
        if forwardProgress <= 0 {
            return pick(
                "That chain looked good, but check where you ended up.",
                "A lot of hopping to stay in the same spot.",
                "Sometimes a shorter path gets you further.",
                "The scenic route. Nice view at least?",
                "Fun chain, but it didn't move the needle much.",
                "All that hopping and you're right where you started.",
                "The long way around. Sometimes simpler is better.",
                "Fancy footwork, but the destination matters too.",
                "Three hops and you didn't gain any ground. Try aiming forward.",
                "That chain went sideways. See if you can point it toward my corner next time.")
        }
        return pick(
            "Nice chain.",
            "You're getting the hang of hopping.",
            "Three in a row. Smooth.",
            "You saw that path before you started, didn't you?",
            "Tidy little chain there.",
            "Three hops, no hesitation. I like the confidence.",
            "That flowed nicely.",
            "Clean sequence. You're learning fast.",
            "Good eye spotting that chain.",
            "Three hops. You're starting to think in chains now.")
    }

    static func longHop(turnsSinceLast: Int) -> String {
        if turnsSinceLast >= 7 {
            return pick(
                "There it is! I was wondering when you'd spot one.",
                "It's been a while since you made a big hop. Welcome back.",
                "One hop just made up for a lot of small steps.",
                "That's what I've been waiting for you to see.",
                "Finally! I was watching you walk right past these.",
                "You've been ignoring the big hops. Glad you found one.",
                "Worth the wait. That one covered a lot of ground.",
                "There's the jump I've been hoping you'd notice.",
                "One big leap after all those little steps. Feels good, right?",
                "You've been taking the stairs. That was the elevator.",
                "That's what happens when you spot the big jumps. Game-changer.")
        }
        return pick(
            "Now that's a hop.",
            "You flew right over the crowd.",
            "Why take five steps when one hop does it?",
            "That's the kind of hop that changes a game.",
            "Big hops like that are how you catch up.",
            "One hop, half the board. Nice.",
            "That piece just skipped the line.",
            "Leapfrog champion over here.",
            "Look at that distance from a single hop.",
            "That's the magic of the big jump. One move, huge progress.",
            "Now you're playing with power. Great hop.",
            "That hop just saved you three turns.")
    }

    static func settingUpHop(setupsGained: Int) -> String {
        if setupsGained >= 2 {
            return pick(
                "That move opened up more than one path. Clever.",
                "One little step with a lot of follow-up. I see you.",
                "Suddenly you have options. Nice setup.",
                "That one quiet move just created a whole menu of hops.",
                "You're building a launchpad over there.",
                "Two setups from one move. You're thinking ahead.",
                "That move just gave you choices. Smart positioning.",
                "One step, two new hop paths. Nicely engineered.")
        }
        return pick(
            "That piece isn't done yet, is it?",
            "Innocent-looking move. I know better.",
            "You're lining something up. I can feel it.",
            "That wasn't just a move. That was a setup.",
            "Quiet moves like that are the dangerous ones.",
            "I see what you're doing. Sneaky.",
            "You're planting seeds. I'll be watching.",
            "That move is going to pay off in a turn or two.",
            "Setting the table. I like the patience.",
            "That's a move with a plan behind it.",
            "You're creating a hop for later. I see it.",
            "That move looks small, but I know what comes next.")
    }

    static func destroyedSetup(setupsLost: Int) -> String {
        if setupsLost >= 2 {
            return pick(
                "You just blocked two of my shortcuts at once.",
                "I had plans through there. Had.",
                "Well, there go my options.",
                "Two runways, one landing. You picked the worst spot for me.",
                "My whole plan just evaporated. Nicely done.",
                "You didn't just block me, you shut down the whole highway.",
                "Two hop paths, gone in one move. You're ruthless.",
                "I had two ways through there. Now I have zero.")
        }
        return pick(
            "I had a hop lined up right there. You saw that, didn't you?",
            "That was going to be a nice shortcut. Was.",
            "Of all the spaces on the board, you found mine.",
            "Well spotted. That was my runway.",
            "You landed right in my way. On purpose, I bet.",
            "That was my express lane. Guess I'm taking the slow road.",
            "Right in my path. You knew exactly what you were doing.",
            "I had plans for that gap. You just closed the door.",
            "And there goes my shortcut. Back to the drawing board.",
            "You have a talent for being exactly where I don't want you.",
            "I was going to hop through there next turn. Not anymore.",
            "You just parked right on my best path. Well played.")
    }

    // MARK: - Teaching

    static func missedMove() -> String {
        pick(
            "Did you see this?",
            "There was another way.",
            "Here, look at this one.",
            "You might've missed this.",
            "Next time, try something like this.",
            "Just so you know, this was on the table.",
            "Something to keep in mind for next time.",
            "Here's one you might not have spotted.",
            "Take a look at what was possible.",
            "This path was hiding in plain sight.",
            "Here's a move worth remembering.",
            "You had this option too. Take a look.")
    }

    // MARK: - Bad

    static func notMovingForward(wentBackward: Bool) -> String {
        if wentBackward {
            return pick(
                "That piece moved further from the goal.",
                "My corner is the other way.",
                "Going backwards can work, but make sure it's on purpose.",
                "That one drifted the wrong direction.",
                "Careful, you're heading away from where you want to be.",
                "That piece is walking home instead of to my corner.",
                "Retreating can be a strategy, but only if you mean it.",
                "You moved, but not toward the finish line.",
                "That went the wrong way. Try to push toward my side.",
                "You need to go the other direction to reach my corner.",
                "That piece is moving away from the goal. Turn it around.")
        }
        return pick(
            "That was more sideways than forward.",
            "Try to move toward my side when you can.",
            "Sideways keeps you busy but doesn't close the gap.",
            "Forward moves are usually worth more than lateral ones.",
            "That move kept you level. See if you can push ahead.",
            "Not every move needs to be forward, but most of the good ones are.",
            "Lateral moves have their place, but the goal is over there.",
            "You're shuffling, not advancing. Try to aim forward.",
            "That didn't gain any ground. Look for moves that push toward my corner.",
            "Sideways is safe, but forward is how you win.",
            "Try to make progress toward my side with each move.")
    }

    // MARK: - Neutral / Environmental

    static func takeYourTime(turnNumber: Int) -> String {
        if turnNumber <= 3 {
            return pick(
                "Take your time. The opening matters.",
                "No rush. Feel out the board first.",
                "The first few moves are worth thinking about.",
                "Early moves set the tone. Think it through.",
                "Don't rush the opening. It echoes through the whole game.",
                "These first moves matter more than you'd think.",
                "The opening shapes everything. Give it a moment.",
                "Good openings win games. Take your time here.")
        }
        return pick(
            "Take your time.",
            "I'll wait. Plan something good.",
            "No rush. Good moves are worth the wait.",
            "Whenever you're ready.",
            "Thinking is half the game. Take a moment.",
            "I'm patient. Plot something clever.",
            "Good things come to those who think it through.",
            "No clock here. Make it count.",
            "Take a breath. The board isn't going anywhere.",
            "I'd rather wait for a great move than rush a bad one.",
            "Think it over. I've got all day.")
    }

    static func cantSwitchWhileHopping() -> String {
        pick(
            "You're still mid-hop. Hold the piece when you're done.",
            "Finish this chain first, or hold down to stop.",
            "Still hopping! Hold your piece to end the turn.",
            "You can stop the chain anytime. Just hold the piece down.",
            "One chain at a time. Hold the piece to finish up.",
            "Still going! Hold down on your piece when you want to stop.",
            "You're in the middle of a chain. Hold the piece to end it.",
            "Not done yet! Hold down to wrap up your turn.",
            "You're still chaining. Hold down on your piece to finish.",
            "Want to stop hopping? Just hold down on the piece.")
    }

    static func notYourPiece() -> String {
        pick(
            "That one's mine.",
            "Those are my pieces. Yours are the other color.",
            "Wrong side! Try tapping one of yours.",
            "That's one of mine. You want the other color.",
            "Hands off! That one belongs to me.",
            "Nice try, but that's my piece.",
            "Yours are the other ones. Those are mine.",
            "I appreciate the interest, but that piece is spoken for.",
            "That's mine! Your pieces are the other color.",
            "Wrong team. Look for your color.")
    }

    static func notYourTurn() -> String {
        pick(
            "Hold on, I'm still thinking.",
            "Wait your turn. I'm not done yet.",
            "Almost. Just give me a second.",
            "Patience. I'm working on something.",
            "Hang on, I'm mid-thought here.",
            "Still my turn! I'll be quick.",
            "Give me a moment. I'm cooking something up.",
            "Easy, I'm still planning my masterpiece.",
            "Not yet! I'm thinking over here.",
            "One second, I'm almost done.")
    }

    static func indecisive(selectionCount: Int) -> String {
        if selectionCount >= 6 {
            return pick(
                "You've looked at a lot of pieces. Any one of them could work.",
                "Sometimes the first instinct is the right one.",
                "Want a hint? Just pick whichever feels right.",
                "There's no wrong choice here. Just go for it.",
                "You've auditioned every piece on the board. Time to cast one.",
                "Analysis paralysis. Just trust your gut.",
                "At this point, any move is better than no move.",
                "You've considered everyone. Now pick your favorite.",
                "Every piece on the board is flattered. Now pick one.",
                "You've done your research. Time to commit.")
        }
        return pick(
            "Still deciding? Take your time.",
            "Any of those pieces would work, honestly.",
            "Go with your gut. You can't really go wrong.",
            "Sometimes it helps to just pick one and see what opens up.",
            "Shopping around? Take your time, there's no wrong answer.",
            "Looking at your options. Smart. But don't overthink it.",
            "A few good choices there. Trust your instincts.",
            "Browsing the lineup. Pick the one that calls to you.",
            "Hard to choose? That means you have good options.",
            "They're all decent moves. Just go with what feels right.")
    }

    static func circularChain(hopCount: Int, extraHops: Int) -> String {
        if extraHops >= 5 {
            return pick(
                "That was a big loop. You ended up close to where you started.",
                "Long chain, but check where you landed.",
                "All those hops and you're almost back where you began.",
                "That was fun to watch, but there might've been a shorter way.",
                "Grand tour of the board. But the destination was one hop away.",
                "That chain went sightseeing. Next time, try the express route.",
                "A lot of movement, not a lot of progress.",
                "You just ran a lap. The goal was a straight line away.",
                "That was a whole adventure that ended where it started.",
                "Beautiful chain, but you looped right back. Try a shorter path.")
        }
        return pick(
            "That chain looped around a bit. There might be a straighter path.",
            "You ended up pretty close to where you started.",
            "The scenic route. Try to aim further forward next time.",
            "Sometimes a shorter chain gets you further.",
            "Nice hops, but you curved back on yourself a little.",
            "That chain had a detour in it. Keep an eye on the end point.",
            "Fun path, but a more direct one would've saved you hops.",
            "You zigzagged a bit there. Try to keep it pointed forward.",
            "That chain wandered a little. Look for straighter paths.",
            "Good hopping, but a couple of those hops looped back around.")
    }

    // MARK: - Helpers

    private static func pick(_ options: String...) -> String {
        options.randomElement()!
    }

    static func oneIn(_ n: Int) -> Bool {
        Int.random(in: 0..<n) == 0
    }
}
