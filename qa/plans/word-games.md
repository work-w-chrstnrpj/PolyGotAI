# Test Plan: Word games in the Lexicon tab, with badges

**Spec:** [issue #13](https://github.com/work-w-chrstnrpj/PolyGotAI/issues/13)
**Owner:** SDET (automation), QA (manual device pass)
**Status:** approved (owner said "Approve, make tickets", 2026-12-11)

`qa/strategy.md` is not filled in yet (status NOT_STARTED), so the defaults below use the project's own check: `bash tools/native/verify.sh <simulator-udid>` (build, unit and UI tests). Terms follow `GLOSSARY.md` (word game, game record, perfect game, Word Relay chain) and ADR-0014.

## Risks

| Risk | Likelihood (1-3) | Impact (1-3) | Score | How we test it |
|---|---|---|---|---|
| A game grades or changes review cards, upsetting the review schedule (breaks ADR-0014) | 2 | 3 | 6 | Repository test: review cards byte-identical after `finishGame` and after Add to training on a word already in training |
| Older learner data fails to load after the game log is added | 1 | 3 | 3 | Persistence test: a document written before the change decodes with an empty game log |
| Game record or XP lost, or XP given twice (double tap on Finish, app killed on results) | 2 | 3 | 6 | Repository test: one `finishGame` = one record, one XP credit; UI test taps Finish twice; manual kill on results screen |
| Quitting a game still gives XP or a record | 2 | 2 | 4 | Repository and UI test: quit leaves record count and XP unchanged |
| Word Search or Crossword shows a broken grid (word misread, crossing letters disagree, word off grid) | 3 | 3 | 9 | Property tests over 500 seeds per builder and both grid sizes; manual visual pass on iPhone and iPad |
| Word Relay rejects real words or accepts nonsense (spell checker differences, capitals, apostrophes, plurals) | 3 | 2 | 6 | Domain tests with a fake checker for rule order; device check with a list of 30 tricky inputs |
| Word Relay turn timer wrong (keeps running in background, counts while the Coach "types") | 2 | 2 | 4 | Domain tests with an injected clock; manual background check |
| Word picker can't fill a game (new learner, no training words, pack missing examples or synonyms) | 3 | 2 | 6 | Picker tests: empty training, A1 learner, every game's field needs; content test over the whole bank: each Rank can fill every game |
| Answer checking too strict or too loose in Gaps and Hangman (case, accents, spaces, dictation punctuation) | 2 | 2 | 4 | Reuse `AnswerChecker` tests; Gaps tests with dictated input ("Happy." → happy) |
| Badges wrong: tier crossed but not awarded, awarded twice, perfect rule misapplied (Timed Quiz under 10, Relay under 20) | 2 | 2 | 4 | `AwardEvaluator` tests at each threshold, boundary ±1 |
| Lifetime counts drift from records after the 1,000 cap | 1 | 2 | 2 | Repository test: 1,005 games keep 1,000 newest records and counts of 1,005 |
| Tab bar visible during a game or practice time not counted | 2 | 2 | 4 | UI test per slice (tab bar hidden); practice tracker smoke on device |
| Grid games unusable on small iPhone or with large text / VoiceOver | 3 | 2 | 6 | UI test at accessibility text size; manual VoiceOver and Dynamic Type pass |
| Hidden unfinished slices leak (a game from a later slice appears) | 1 | 2 | 2 | UI test lists the games shown per slice |

## Scope by level

| Behaviour / criterion | Unit | Integration | API | UI | Manual | Notes |
|---|---|---|---|---|---|---|
| Games entry on Lexicon home opens the games list (stories 1, 28) | | | | x | x | Tab bar hidden in game |
| Picker: training words first, Rank fill-in, chosen pack (2–4) | x | | | | | Seam 2 |
| Timed Quiz: 60 s, 4 choices, score, perfect needs ≥10 correct, no wrong (5) | x | | | x | | Seam 1, injected clock |
| Challenge: 10 mixed kinds, 3 lives, ends on 0 lives (6) | x | | | | x | |
| Hangman: 6 misses, repeated letter not a miss, win and lose (7, 8) | x | | | x | x | Picture checked by hand |
| Gaps: blank from example, typed or chosen, dictation button present (9, 10) | x | | | x | x | Dictation on device |
| Word Relay: last-letter rule, no repeats, 15 s timer, Coach reply, Coach loses with no word, perfect at 20 (11–13) | x | | | | x | Seam 3 fake checker; real checker on device |
| Word Search: build validity, drag selection, clues (14, 15) | x | | | x | x | Property tests; drag by hand on iPad and iPhone |
| Crossword: build validity, entry, clues (16) | x | | | x | x | Property tests |
| Instant right or wrong feedback (17) | x | | | | x | |
| Results screen lists every word and meaning (18) | | | | x | | |
| Add to training creates a card only if none exists (19) | | x | | x | | Seam 4 |
| XP once per finished game; quit gives nothing (20, 21) | | x | | x | | Seam 4 |
| Lexicon practice time counted (22) | | | | | x | Existing tracker tests cover the marker |
| Review cards never graded (23) | | x | | | | Seam 4 |
| Per-game badges 5/25/100, Played all seven, Perfect 1/10/25 (24–26) | x | | | | | Seam 5 |
| Game log decodes old documents; 1,000 cap with lifetime counts | | x | | | | Seam 4 |
| VoiceOver, Dynamic Type, Dark Mode, iPhone and iPad (27) | | | | x | x | UI test at large text; manual VoiceOver |

## Criteria to make measurable

These spec phrases are vague; the tickets should carry the rewrite in brackets.

- "Hangman uses a friendly picture" → [a balloon that loses one step of air per miss, 6 steps; no person or gallows].
- "Drag across the letters feels natural" → [a straight drag across, down or diagonal selects those letters; a word is found when the selection matches it forwards; works with finger and Apple Pencil].
- "Instant feedback" → [right or wrong shown within 0.3 s of the answer, before the next item].
- "Enough words" → [a game starts only when the picker returns its full count (Timed Quiz 30, Challenge 10, Hangman 1, Gaps 10, Word Search 6, Crossword 5); otherwise it fills from the current Rank, then lower Ranks].

## Out of scope

- Today card, online AI, multiplayer, leaderboards (spec out of scope).
- Badge artwork (SF Symbols only).
- Retesting existing Lexicon training, enricher and FSRS behaviour beyond "unchanged" (their tests must stay green).

## Test data and environments

- Synthetic learner data and isolated stores only; never the owner's data (AGENTS.md).
- Fixture learners: new learner (no training words, Rank A1), mid learner (40 training words, Rank B1), heavy player (1,005 game records, near every badge threshold).
- A fixed word list for grid tests, including long words (12+ letters), short words (3 letters) and words that can't cross.
- Simulators: iPad (A16) and iPhone 18 Pro Max; one small iPhone size for grid layout.
- Physical iPhone and iPad for the manual pass. Human-only: real dictation into Gaps, Word Relay with the real spell checker, VoiceOver on the grid games, putting the app in the background mid-turn.

## Entry criteria

- The slice's dev tickets are `in-review`, `verify.sh` is green for unit tests, and the build is installed on the iPad and iPhone.

## Exit criteria (per slice)

- `verify.sh` passes (unit and UI tests), including the slice's new tests.
- Grid property tests pass for 500 seeds per builder (slice 3).
- Manual pass has no open S1 or S2 bug.
- Review-card and old-document tests green (ADR-0014 holds).

## Tickets

Dev tickets: #14 (game log), #15 (Games list and Gaps), #16 (Timed Quiz), #17 (Hangman), #18 (badges), #21 (Challenge), #22 (Word Relay), #24 (Word Search), #25 (Crossword).

| Ticket | Type | Blocked by | Covers |
|---|---|---|---|
| #19 Automate: slice 1 word games UI flow | automation | #15, #16, #17 | stories 1, 5, 7, 9, 18–21, 28 |
| #20 QA: slice 1 word games device pass | qa | #15, #16, #17, #18 | stories 5–10, 17, 22, 27 |
| #23 QA: slice 2 word games device pass | qa | #21, #22 | stories 6, 11–13 |
| #26 Automate: slice 3 word games UI flow | automation | #24, #25 | stories 14–16 |
| #27 QA: slice 3 word games device pass | qa | #24, #25 | stories 14–16, 27 |
