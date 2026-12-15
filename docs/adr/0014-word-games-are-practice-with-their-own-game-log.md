# ADR-0014: Word games are practice, with their own game log

**Status:** accepted
**Date:** 2026-12-11
**Ticket:** spec #13 (https://github.com/work-w-chrstnrpj/PolyGotAI/issues/13)
**Input:** none
**Supersedes:** none

## Context

The Lexicon tab gets seven **word games** (Timed Quiz, Challenge, Hangman, Gaps, Word Relay, Word Search, Crossword) with their own badges, including a "perfect game" badge. Games use Lexicon words, so they could grade FSRS review cards (ADR-0004), but a fast, playful game is a poor recall signal and would distort the review schedule. Badges need a score and a perfect flag per game. The existing Lab activity log (`LabActivity`) holds only a kind and a date.

## Decision

Word games never grade review cards. They count as **practice time** in the Lexicon practice area (ADR-0012) and give a flat XP amount per **finished** game (the same as one Lexicon training round, with no perfect bonus and nothing for a game the learner quits). Missed words can be sent to training from the results screen with **Add to training**, which only creates a review card if the word has none. Each finished game is saved as a **game record** (game, date, score, perfect, word ids) in a new optional list in the learner document (ADR-0002), capped at 1,000 records and read with `decodeIfPresent`, so older documents load unchanged and no migration runs. The owner approved this schema change on 2026-12-11.

## Alternatives

- Grade review cards from game answers: timed and guessed answers would push cards to wrong intervals.
- Reuse the `LabActivity` log: it has no score or perfect flag, and adding them changes a Lab type for a Lexicon feature.
- No stored results, badges from counters only: the per-game and perfect-game tiers could not be worked out again from stored data, unlike the other v2 badges.

## Consequences

Badges for games are worked out by `AwardEvaluator` from game records, like the other v2 badges. Review scheduling stays the same. Game screens must carry the `.practiceScreen(area: .lexicon)` marker. The record cap drops the oldest records, so the game log also keeps lifetime counts per game (finished and perfect), and tiered badges read those counts, not the records. Changing whether games grade cards needs a new ADR.

**Implementation note (2026-12-11, ticket #14):** Lexicon training has no per-round XP; each rated card earns one 10 XP credit. "One Lexicon training round" is therefore read as one full-credit `exercise` reward (10 XP) per finished game, keyed by the game id so it is paid once and never discounted as a repeat. It counts toward practice days and the streak. The owner confirmed this on 2026-12-11: 10 XP per finished game with no repeat discount, because each game gets its own activity id. `finishGame` also stores a game as perfect only when the glossary minimum is met (Timed Quiz score 10, Word Relay chain 20), and a stored game record with an unknown game is skipped on load, so the learner document still opens.

**Note (2026-12-15, #33):** A game with no learner move counts as quit (owner decision 2026-12-15): a Word Relay timeout before the learner adds a word, or a Timed Quiz that times out with no answer, saves no record and gives no XP, streak day or badge progress. Game types say this with `hasLearnerMove`, and `finishGame` saves nothing when it is false.
