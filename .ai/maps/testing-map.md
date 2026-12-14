# PolyGotAI Testing Map

- Unit and integration (Swift Testing, hosted) → `application/SpeechCoachAITests/`
- UI (XCUITest) → `application/SpeechCoachAIUITests/`
- Build and run everything → `tools/native/verify.sh <simulator-uuid>`
- Screen copy rules → `tools/native/copy-audit.sh`
- Content validation scripts → `tools/curriculum/`
- Content tests → `application/SpeechCoachAITests/CourseContentTests.swift`, `TrackContentTests.swift`, `LexiconTests.swift`
- Badges → `application/SpeechCoachAITests/AwardEvaluatorTests.swift`, `CoachExamBadgeTests.swift`, `WordGameBadgeTests.swift` (word game badges, #18), `RewardDeliveryTests.swift`
- Word games → `application/SpeechCoachAITests/WordGameLogTests.swift` (game log, #14), `WordGameBadgeTests.swift` (#18), one `<Game>GameTests.swift` per game (TimedQuiz, Challenge, Hangman, Gaps, WordRelay, WordSearch, Crossword); UI: `SpeechCoachAIUITests/WordGamesUITests.swift` (list, Gaps, Hangman) and `TimedQuizUITests`, `ChallengeUITests`, `WordRelayUITests`, `WordSearchUITests`, `CrosswordUITests`
- Manual cases and runs → `qa/`
- Docs → `docs/testing/test-specification.md`
