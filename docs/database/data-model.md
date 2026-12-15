# Data model (v2)

> **Phase 7 (2026-10-26):** Communication practice, Generated practice, Vocabulary discovery and the v1 Word of the day were removed with their stored fields (`communication`, `generatedPractice`, `wordOfDay`); mentions of them below are historical. See [TDD › Phase 7 rework](../tdd/tdd.md#phase-7-rework-2026-10-26).

> Source of truth: `Infrastructure/Persistence/LearnerSchema.swift` and `LearnerRepository.swift`. Detailed v1 field history: [history/v1/database](../history/v1/database/data-model.md).

## Storage

| Store | What | Where |
| --- | --- | --- |
| SwiftData `LearnerSchemaV1` | `StateRow` (one learner document as JSON + epoch), `AttemptRow` (recording attempt snapshots), `FileIntentRow` (pending audio finalize/delete) | App container, excluded from device backup |
| Private files | Recorded audio | `PrivateFileStore`, protected app directory |
| Keychain | Learner's AI provider keys | `ProviderCredentialStore` |
| App bundle (read-only) | Course catalog, coach tracks (v2), audio, award catalog | `Resources/` |

## Learner document (in `StateRow`)

`preferences` (coach, background, appearance, countdown, …) · `lessonJourneys` (per lesson and version: current activity, responses, drafts, completion) · `vocabularyEnrollments` · `vocabularyExposures` · `vocabularyRecalls` · `reviewCards` (FSRS-6) · `senseCredits` · `customTopics` · `openRecall` · `dailyChoice` · `confidenceNote` · `attemptFormats` · `reviewSettings` · `practiceGoal` · `speakingPracticeArchives` · `learningResources` · `generatedPractice` · `wordOfDay` · `rewards` (ledger) · **v2:** `passedJumpTests` (levels opened by a perfect jump test) · `lexicon` (active groups, daily word, Lexicon in Action waits) · `games` (word game log, ticket #14). The document has hand-written `CodingKeys`: a new field must be added to the enum, `init(from:)` and `encode(to:)`, or it silently does not persist.

## Rules

- **No SwiftData migration** without owner approval. New data goes in as **optional** Codable fields on the learner document (default `nil`), so older documents still decode.
- Never rename or remove a stored enum case (e.g. `LearnerPreferences.Coach`). Only add.
- Every write checks the learner-data epoch and rolls back on failure. "Delete all learning data" replaces the epoch and clears files.
- Content is versioned separately from learner data. A journey records the lesson `contentVersion` it started with; old versions stay in `archivedLessons` so saved work reopens exactly.

## v2 additions (planned)

| Phase | Addition | Shape |
| --- | --- | --- |
| 1 ✅ | First answer per exercise | The existing `firstResponseText` on the journey response holds it (tiles joined by spaces, order items and match pairs joined by " \| "). No new field |
| 1 ✅ | Result and lesson accuracy | Recomputed from the stored first answer with `ExerciseSpec.result(forStored:)`; not stored |
| 2 | Track lessons | Same `lessonJourneys`, keyed by unique lesson id |
| 4 | Speech Lab attempts | Optional `speechLabAttempts: [SpeechLabAttempt]` (area, item id, date, accuracy/wpm/pauses, optional recording id) |

## Phase 13 — reading checkpoints (2026-10-26)

The existing lesson-journey JSON gains optional `readingPageIndex: Int?` and `readingCompletedAt: Date?`. Old documents omit both and decode without migration. Reading navigation commits the same journey with its existing responses; reading alone awards no exercise completion. New topic lessons use distinct IDs and content version 2. Retired lesson definitions live in bundled track `archivedLessons`, not in learner storage, and remain resolvable by exact ID/version. No owner data is reset or deleted.

## Practice time (2026-11-09, ticket #5)

New optional learner-document field `practice: PracticeLog?` (decoded with `decodeIfPresent`; absent in older documents, which load with an empty log; no SwiftData migration, owner-approved). `PracticeLog.stretches` is a list of `PracticeStretch` (`start`, `seconds` of active time, `area` = `lesson` | `lexicon` | `lab`); only stretches of a minute or more are kept, and a stretch counts toward the day it started on. It sits beside, and never changes, screen time (`usage: UsageLog`). Erase all data clears it with the rest of the document.

## Word games — game log (2026-12-11, ticket #14)

New optional learner-document field `games: GameLog?` (decoded with `decodeIfPresent`; absent in older documents, which load with an empty log; no SwiftData migration, owner-approved 2026-12-11, ADR-0014). Types live in `Domain/WordGameLog.swift`:

- `GameLog.records`: the newest 1,000 `GameRecord`s, oldest first (`id` UUID, `game` = `timedQuiz` | `challenge` | `hangman` | `gaps` | `wordRelay` | `wordSearch` | `crossword`, `date`, `score`, `perfect`, `wordIDs` = Lexicon word ids). Older records drop off; never rename a `WordGame` case. A stored record whose game this build doesn't know is skipped on load (its tally is kept), so the learner document still opens.
- `GameLog.tallies`: lifetime `GameTally` (`finished`, `perfect`) keyed by the game's raw value. They keep counting after records drop off; badges read them.

`LearnerRepository.finishGame(id:game:score:perfect:wordIDs:epoch:)` (`LearnerRepository+Games.swift`) checks the learner-data epoch, then saves the record, updates the tally and credits XP in **one write** (the same write evaluates awards). A record keeps each word id once, at most 100. `perfect` is stored only when the game's `minimumPerfectScore` is met (Timed Quiz 10, Word Relay 20, others 0). XP is one `exercise` reward transaction whose source and activity are `game/<id>` (history reason "Finished a word game"), so it is always full credit (10 XP, the same as one Lexicon training credit), with no perfect bonus and no repeat discount, and it counts toward practice days and the streak. It is paid once: finishing the same game id again changes nothing, even after its record has dropped out of the log. If the clock moved backward the game is saved without XP, like other clock problems. A quit game calls nothing. Games never read or write `reviewCards`, `vocabularyEnrollments` or `vocabularyRecalls` (ADR-0014). Erase all data clears the log with the rest of the document.

## Phase 15 — Lab videos and timed tests (2026-10-26)

`SpeechLabState` (the existing optional `speechLab` JSON field) gains an optional `extras: LabExtrasState?`: `watched` (video ID → date marked), `fingerprints` (test kind → short hashes of past items, capped at 400 per kind) and `recentThemes` (test kind → last themes used). Older documents omit it and decode unchanged; no SwiftData migration. Item text is not stored, only hashes. Timed-writing feedback is saved in the existing `labFeedback` list with the new mode `writing`. Erase all data clears it with the rest of the document.

