# Badge, achievement, milestone and reward catalog

> v2 (2026-10-25): catalog kept. Coach-track and Speech Lab awards may be added in later phases; v1 trainer-specific families map to the matching coach tracks.

> Catalog v1 — adopted by the owner on 2026-10-19 (Asia/Manila). All 68 award families, names, classifications and listed initial tiers are the approved product catalog. None is implemented or earned. Seven starter entries are carried forward and 61 additions are adopted in v1; provenance is historical, not pending owner selection. Exact content instances, qualified learning-rubric validation and unresolved operational policies remain prerequisites to activation. Existing approved XP/gold values remain authoritative; no extra badge currency is adopted.

> **v2 revision — 2026-10-30 (owner: "Yes, build it").** The catalog is now 83 families: the 68 below plus 15 new v2 badges. What changed:
> - **Hidden (43):** families that need assessed evidence nothing in the app collects, or whose feature was removed (all EF, LE, CV-02–04, IV-02–04, CM, AR, WR, TR-xxS, TR-03C/05C/06C/07C, P-08, CR-02, CR-03). They never show; nobody holds them.
> - **Legacy (4):** P-02 and TR-01C/02C/04C are reachable only through the hidden introduction lesson. They show only to a learner who already earned them.
> - **Renamed:** P-05 is now "First Spoken Answer" (a recorded answer in a lesson's speaking step).
> - **Rewired to current features:** P-06 First Conversation and CV-01 Conversation Practice (5/10/25/50) count Talk free-talk and scenario conversations; P-07 First Interview and IV-01 Interview Practice (5/10/25) count Talk interviews; CR-04–CR-09 need every ready course lesson of that rank; CR-10 needs all six ranks.
> - **New (15):** First Coach Lesson; Grammarian Completed (reuses the Grammarian art); Pronunciation Completed; Coaches Completed (1/3/6/11); All-round Learner; Words Reviewed (50/250/1,000/5,000); Lexicon Days (7/30/100); Your Own Topic; Words in Action (10/50/100); First Video; Videos Watched (10/25/50/100); Video Topics Completed (1/5/14); First Timed Test; Timed Tests (5/25/100); All Three Tests. They use an SF Symbol until artwork exists.
> - **Rules:** `AwardEvaluator.swift` works badges out from stored data on every save and when the badge screens open, so earlier work counts. Earned badges are never taken back. Levels, time in the app, rank tests, coach stages and Easy words stay Progress milestones and are not duplicated as badges. A conversation counts after two partner replies; a timed test counts when it ends. Before the activity log existed, saved Talk and writing feedback stand in.
> - Data: `catalog.json` fields `visibility`, `symbol`, `tiers` are optional; `LabExtrasState.activities` is optional. Old learner data decodes unchanged. Source: `tools/curriculum/update_awards_v2.py` (idempotent).

> **Word game badges — 2026-12-11 (#18, spec #13, ADR-0014).** The catalog is now 106 families: the 97 already in `AwardCatalog.json` plus the nine below. Existing families are unchanged. See [Word game badges](#word-game-badges).


## What this inventory counts

A **badge** is a collectible representation of an eligible achievement. An **achievement** is its rule/evidence event. A **milestone** marks a defined course/goal threshold and need not have collectible artwork. **XP/gold** are economic entries, not proficiency. The same event may produce several truthful descriptions, but cannot mint duplicate rewards.

This list has **68 award families**: fixed badges, explicitly listed tier families and parameterized lesson/topic/unit/objective families. It is not a claim of exactly 68 finished badge images. Exact lesson/topic/objective/sense-set instances depend on reviewed content and the release completeness matrix. Never invent those counts or activate a family over an empty/partial prerequisite set. This is the adopted v1 family inventory against current scope; later product scope changes require a catalog revision.

Award identifiers use the AW- namespace, distinct from EF curriculum objectives and TR trainer-role IDs. The owner adopted all listed family names, classifications and initial tier values; implementation and visual art remain separate. "Carried forward" identifies the original seven-item subset; "Added in v1" identifies the 61 adopted additions. Neither provenance label means implemented or earned. Do not expose planned conversation/live modes, unpublished levels or unsupported audio assessment as earnable merely because a catalog row exists. Visual design follows catalog/rule review; this document selects no shape, palette, rarity material, tier artwork or animation asset.

## Inventory summary

| Category | Award families |
| --- | ---: |
| Participation and first completions | 8 |
| Consistency and return | 5 |
| Course progress: fixed CEFR requirements | 10 |
| English Foundations | 6 |
| Vocabulary, comprehension and introduction transfer | 5 |
| AI conversation | 4 |
| Interview practice | 4 |
| Communication and public speaking | 6 |
| Articulation and expression | 3 |
| Creative writing and storytelling | 3 |
| All coach tracks (ten) | 14 |
| **Total** | **68** |

## Common eligibility rules

- Participation/completion requires the defined core attempts plus correction/self-review; success scores are not completion gates. Quiet/offline alternatives retain equivalent general participation credit; modality-specific awards must state the actual modality.
- Learning badges require a named versioned objective/task/rubric and qualified review of level, natural target opportunities and exact thresholds before activation. An unseen independent task, assistance/modality and delayed evidence are explicit; missing/declined/deleted evidence is unavailable, not a pass or proof of forgotten skill.
- For this adopted catalog, learning badges apply the source objective’s unfamiliar-task and delayed criteria, normally day 7 ±2/day 28 ±3 from initial teaching. Record actual practice and delay; source-specific criteria take precedence. If the source has no reviewed numeric rubric or delayed-task design, that badge remains blocked pending definition rather than auto-awarded. Initial numbers are operational proposals, not validated CEFR cutoffs.
- A one-time task success may appear as a progress observation before a retained-learning badge is eligible. Course completion, retained ability and improvement are different claims. Baseline-to-comparison improvement additionally requires reviewed comparable evidence; no extra generic “English mastered” badge is defined.
- Fixed one-time badge identity uses family/rule version and learner; parameterized badges add objective/content-set identity; tier awards add threshold. Currency/reward identity remains linked to the original eligible event, not the number of badges. Cross-entry/trainer repeats cannot pay twice.
- All ten coaches preserve the fixed CEFR course. Trainer-completion/skill badges below apply only to explicit specialist practice; coach choice cannot become a course prerequisite.
- Awards do not create gold bonuses, locked coaches, paid AI requirements, levels or new available content. Private progress, opt-in evidence retention and the existing no-leaderboard/no-auto-share policy remain unchanged.

## Participation and first completions

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-P-01 | First Practice | Participation badge | First eligible completed activity with required correction/self-review; quiet route equally eligible. | Carried forward |
| AW-P-02 | Introduction Completed | Completion badge | INTRO-01 core activities completed through the approved spoken/quiet route; not independent proficiency. | Carried forward |
| AW-P-03 | First Lesson | Completion badge | First reviewed available CEFR lesson completed under its fixed rule, whichever coach presents it. | Added in v1 |
| AW-P-04 | First Rated Review | Participation badge | First explicit rated vocabulary recall review; opening/revealing a card alone is insufficient. | Added in v1 |
| AW-P-05 | First Speaking Self-review | Participation badge | Complete an actual recorded speaking attempt and its self-review; no cloud success or saved recording required. Quiet route retains other participation awards. | Added in v1 |
| AW-P-06 | First Conversation | Participation badge | First completed delivered back-and-forth AI conversation meeting CP-QA04 and session completion; one-shot feedback does not count. | Added in v1 |
| AW-P-07 | First Interview | Participation badge | First completed question/answer/response-dependent follow-up/review loop under CP-QA05; not an interview-skill claim. | Added in v1 |
| AW-P-08 | First Story | Participation badge | Complete a reviewed written or spoken story task with self-review; record modality and fiction mode, not speaking mastery. | Added in v1 |

## Consistency and return

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-C-01 | Back to Practice | Consistency badge | Three eligible sessions on distinct local dates; existing draft criterion, not necessarily consecutive. | Carried forward |
| AW-C-02 | Practice Days | Tiered consistency badge | Initial adopted lifetime eligible practice-date milestones: 10, 30, 100 and 365 distinct dates; multiple sessions on one date count once. | Added in v1 |
| AW-C-03 | Practice Streak | Tiered consistency badge | Initial adopted continuity milestones: 3, 7, 14, 30, 100 and 365 consecutive local dates under approved Freeze/Repair policy; identify protected dates, never backfill learning evidence. | Added in v1 |
| AW-C-04 | Daily Plans Completed | Tiered completion badge | Initial adopted eligible completed-plan totals: 1, 7, 30 and 100, at most one per local date; time goal alone does not complete the plan. | Added in v1 |
| AW-C-05 | Welcome Back | One-time participation badge | First eligible return session after the adopted initial gap of at least seven missed local dates; no blame, extra currency or repeat farming. Exact date/eligibility policy required. | Added in v1 |

## Course progress: fixed CEFR requirements

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-CR-01 | Lesson Completed — {lesson} | Per-lesson milestone | Every required core activity/correction/self-review of that versioned available lesson is completed. Summary only; no second lesson payout. | Added in v1 |
| AW-CR-02 | Topic Completed — {topic} | Per-topic milestone | All required available lesson IDs in the reviewed topic completion set are completed; unavailable content cannot be skipped to earn it. | Added in v1 |
| AW-CR-03 | Unit Completed — {unit} | Per-unit milestone | All required reviewed topics/lessons in that unit version are completed. Exact completion set must exist before activation. | Added in v1 |
| AW-CR-04 | A1 Course Completed | Course-completion badge | All required published A1 five-skill lessons/coverage and the reviewed completion checklist close; no certification or automatic global-proficiency claim. | Carried forward |
| AW-CR-05 | A2 Course Completed | Course-completion badge | All required published A2 five-skill lessons/coverage and the reviewed completion checklist close; no certification or automatic global-proficiency claim. | Added in v1 |
| AW-CR-06 | B1 Course Completed | Course-completion badge | All required published B1 five-skill lessons/coverage and the reviewed completion checklist close; no certification or automatic global-proficiency claim. | Added in v1 |
| AW-CR-07 | B2 Course Completed | Course-completion badge | All required published B2 five-skill lessons/coverage and the reviewed completion checklist close; no certification or automatic global-proficiency claim. | Added in v1 |
| AW-CR-08 | C1 Course Completed | Course-completion badge | All required published C1 five-skill lessons/coverage and the reviewed completion checklist close; no certification or automatic global-proficiency claim. | Added in v1 |
| AW-CR-09 | C2 Course Completed | Course-completion badge | All required published C2 five-skill lessons/coverage and the reviewed completion checklist close; no certification or automatic global-proficiency claim. | Added in v1 |
| AW-CR-10 | English Course Path Completed | Course-completion badge | All six reviewed A1–C2 course-completion sets close; include required interview/business coverage where the release checklist requires it. Does not mean certified C2 proficiency. | Added in v1 |

## English Foundations

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-EF-01 | Word Types Completed | Foundation-completion badge | Complete every required reviewed child lesson in the versioned EF-01 word-types set, including nouns, pronouns and other adopted word classes. Completion only. | Added in v1 |
| AW-EF-02 | Sentence Structure Completed | Foundation-completion badge | Complete the EF-02 required set: subject/predicate/object/complement, order, sentence types/boundaries and applicable punctuation. | Added in v1 |
| AW-EF-03 | Agreement and Verb Forms Completed | Foundation-completion badge | Complete the required EF-03 set: be/have/present agreement, auxiliaries/base forms, reference and later reviewed complex-subject cases. | Added in v1 |
| AW-EF-04 | Phrases and Clauses Completed | Foundation-completion badge | Complete the required EF-04 phrase/clause set at its mapped levels; a few introductory A1 tasks cannot earn whole-strand completion. | Added in v1 |
| AW-EF-05 | Progressive Grammar Completed | Foundation-completion badge | Complete the required EF-05 tense/aspect/modals/conditionals/passives/reported-speech and later grammar set across its mapped levels. | Added in v1 |
| AW-EF-06 | Grammar in Use — {child objective} | Per-objective learning badge | Named reviewed EF child objective meets EF-AC03/04/05 productive, communicative and delayed/transfer criteria. Concept identification alone cannot earn it. | Carried forward |

## Vocabulary, comprehension and introduction transfer

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-LE-01 | Words Recalled Later — {sense set} | Per-set learning badge | Selected versioned word senses meet reviewed productive recall at day 7 ±2 and day 28 ±3; actual exposure/support recorded. Use IL thresholds for INTRO-01 only. | Carried forward |
| AW-LE-02 | Words in a New Context — {sense set} | Per-set learning badge | Appropriately use the selected senses in an unfamiliar reviewed context and pass the matching delayed productive-use checks; preserve senses rather than merely counting words. | Added in v1 |
| AW-LE-03 | Introduction in a New Situation | Learning badge | INTRO-01 reviewed unfamiliar introduction/follow-up task succeeds and its required delayed vocabulary recall is present; no automatic CEFR-level promotion. | Carried forward |
| AW-LE-04 | Reading Understood — {objective} | Per-objective learning badge | Meet a reviewed reading-comprehension rubric on unseen comparable texts plus delayed checks; source meaning is preserved, not guessed from a familiar answer. | Added in v1 |
| AW-LE-05 | Listening Understood — {objective} | Per-objective learning badge | Meet a reviewed audio-source comprehension rubric on unseen comparable material plus delayed checks; transcript-only work is reading evidence, not listening proof. | Added in v1 |

## AI conversation

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-CV-01 | Conversation Practice | Tiered participation badge | Initial adopted totals of 5, 10, 25 and 50 distinct completed CP-QA04 conversation sessions with review; meaningful-repeat/session identity rules prevent duplicate counts. | Added in v1 |
| AW-CV-02 | Relevant Follow-ups — {objective} | Learning badge | In a new reviewed exchange, ask two relevant questions including one response-dependent follow-up under TR-JOUR criteria; repeat comparable delayed checks. | Added in v1 |
| AW-CV-03 | Clarification in Use — {objective} | Learning badge | Notice an understood/unclear point, ask an appropriate clarification and respond consistently to the received answer in a new task plus delayed checks; no inference about internal attentiveness. | Added in v1 |
| AW-CV-04 | Everyday Scenario Achieved — {scenario objective} | Per-objective learning badge | Achieve the reviewed practical outcome in a new comparable role-play and delayed checks without scripted help; not a generic fluent-conversation claim. | Added in v1 |

## Interview practice

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-IV-01 | Interview Practice | Tiered participation badge | Initial adopted totals of 5, 10 and 25 completed CP-QA05 interview sessions, with review and eligible-session deduplication. | Added in v1 |
| AW-IV-02 | Experience Explained — {objective} | Learning badge | In a fresh reviewed interview task, convey purpose and two relevant factual details with suitable organization and a meaningful follow-up answer; pass comparable delayed checks without inventing experience. | Added in v1 |
| AW-IV-03 | Interview Follow-up Handled — {objective} | Learning badge | Answer a previously unseen response-dependent follow-up relevantly and consistently with the earlier account, under the reviewed rubric and delayed checks. | Added in v1 |
| AW-IV-04 | Interview Transfer — {role/objective} | Learning badge | Meet the scoped interview English/organization rubric in an unfamiliar comparable scenario and delayed checks; changed technical demands cannot be treated as like-for-like improvement. | Added in v1 |

## Communication and public speaking

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-CM-01 | Clear Message — {objective} | Learning badge | Convey the main point and relevant supporting information under a reviewed unfamiliar-task rubric and delayed checks; PREP/BLUF naming is not required. | Added in v1 |
| AW-CM-02 | Accurate Summary — {objective} | Learning badge | Preserve three reviewed source key points without material contradiction/invention on new and delayed tasks; identify audio versus text source evidence. | Added in v1 |
| AW-CM-03 | Listening and Responding — {objective} | Learning badge | Paraphrase an actual audio exchange accurately and give a relevant follow-up in new/delayed tasks; no inferred empathy or confidence score. | Added in v1 |
| AW-CM-04 | Supported Opinion — {objective} | Learning badge | State an opinion with relevant reasons/evidence and respond to a reasonable objection under reviewed new/delayed task criteria; no rigid acronym requirement. | Added in v1 |
| AW-CM-05 | Constructive Disagreement — {objective} | Learning badge | Represent the other view fairly, explain a difference respectfully and propose a constructive response in reviewed unfamiliar/delayed scenarios. | Added in v1 |
| AW-CM-06 | Presentation and Questions — {objective} | Learning badge | Deliver the level-appropriate organized message and relevantly answer reviewed audience questions in new/delayed tasks; no body-language or confidence inference. | Added in v1 |

## Articulation and expression

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-AR-01 | Clear Speech Target — {target} | Per-target learning badge | Qualified listening or validated audio assessment confirms meaning and the reviewed target on two fresh utterances, plus comparable delayed tasks under TR-SPEAK; no transcript-only acoustic badge. | Added in v1 |
| AW-AR-02 | Word-finding in Use — {objective} | Learning badge | Retrieve suitable expressions for the reviewed meaning under defined support/time conditions in new and delayed tasks; no diagnosis or universal faster-speaking goal. | Added in v1 |
| AW-AR-03 | Paraphrase in Use — {objective} | Learning badge | Express the intended meaning with suitable alternative wording without answer hints in reviewed unfamiliar/delayed tasks; preserve fact/fiction mode. | Added in v1 |

## Creative writing and storytelling

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-WR-01 | Story with Structure — {objective} | Learning badge | Meet reviewed TR-WRITE setup/event/outcome, two relevant concrete details and consistent follow-up criteria on new/delayed story tasks; record written versus spoken modality. | Added in v1 |
| AW-WR-02 | Purposeful Revision — {objective} | Learning badge | Independently revise a fresh draft to meet two reviewed meaning/clarity goals while preserving intended voice/facts, then repeat on delayed material; accepting a generated rewrite alone is insufficient. | Added in v1 |
| AW-WR-03 | Story Retold — {objective} | Learning badge | Retell or change perspective coherently while preserving the chosen story/source facts in new and delayed tasks; scripted read-aloud is not unaided retelling. | Added in v1 |

## All coach tracks

Adopted artwork exists for seven of the ten coaches; the three newer coaches have no signature yet.

| ID | Name / family | Type | Adopted condition / activation prerequisite | Provenance |
| --- | --- | --- | --- | --- |
| AW-TR-01C | Teacher Practice Completed | Trainer-completion badge | First actual completed reviewed Teacher specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-01S | Teacher: Independent Application — {objective} | Trainer learning badge | TR-TEACH fresh 4/5 target responses and independent linked communicative task; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |
| AW-TR-02C | Grammarian Practice Completed | Trainer-completion badge | First actual completed reviewed Grammarian specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-02S | Grammarian: Grammar Applied — {objective} | Trainer learning badge | TR-GRAM productive 4/5 and target used appropriately in two natural unfamiliar-task opportunities; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |
| AW-TR-03C | Librarian Practice Completed | Trainer-completion badge | First actual completed reviewed Librarian specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-03S | Librarian: Meaning Recalled and Used — {objective} | Trainer learning badge | TR-LIB source comprehension 2/3 per tested modality and productive sense recall/use 4/5; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |
| AW-TR-04C | Journalist Practice Completed | Trainer-completion badge | First actual completed reviewed Journalist specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-04S | Journalist: Questions and Accurate Summary — {objective} | Trainer learning badge | TR-JOUR two relevant questions including response-dependent follow-up and three-key-point faithful summary; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |
| AW-TR-05C | Business Professional Practice Completed | Trainer-completion badge | First actual completed reviewed Business Professional specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-05S | Business Professional: Purposeful Workplace Exchange — {objective} | Trainer learning badge | TR-BIZ purpose, two relevant facts/reasons, suitable next step and one meaningful follow-up; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |
| AW-TR-06C | Speaker Practice Completed | Trainer-completion badge | First actual completed reviewed Speaker specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-06S | Speaker: Intelligible Target Delivery — {objective} | Trainer learning badge | TR-SPEAK qualified audio judgment on two fresh target utterances and reference anchors; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |
| AW-TR-07C | Creative Writer Practice Completed | Trainer-completion badge | First actual completed reviewed Creative Writer specialist pack with required attempts/self-review. Selecting the character or using it to present a CEFR lesson does not count. | Added in v1 |
| AW-TR-07S | Creative Writer: Coherent Creative Expression — {objective} | Trainer learning badge | TR-WRITE coherent setup/event/outcome, two concrete details and consistent follow-up, with written/spoken evidence separate; include reviewed new-task and day-7/day-28 evidence before a retained specialist-skill claim. One objective does not prove mastery of the profession. | Added in v1 |

## Word game badges

Added 2026-12-11 (#18). `AwardEvaluator` works them out from the game log's lifetime counts per game (`GameLog.tally`), which keep counting after old game records leave the log, so earlier games count. Earned badges are never awarded twice or taken back. They use an SF Symbol until artwork exists. A badge stays hidden, even once earned, until its games are in the Lexicon games list (`WordGame.listed` in `Domain/WordGameLog.swift`). One rule per badge (`AwardEvaluator.gameBadgeRequirement`): a game's own badge needs that game listed, Played All Seven needs all seven, and Perfect Game needs any one. Badge lists, recent badges and celebrations all use it. Rule version `aw-word-games-1`, binding `SC-owner-2026-12-11`.

| ID | Name | Type | Condition | Symbol |
| --- | --- | --- | --- | --- |
| AW-WG-01 | Timed Quiz | Tiered participation badge | Finish 5, 25 and 100 Timed Quiz games. | `gauge.with.needle.fill` |
| AW-WG-02 | Challenge | Tiered participation badge | Finish 5, 25 and 100 Challenge games. | `flag.checkered` |
| AW-WG-03 | Hangman | Tiered participation badge | Finish 5, 25 and 100 Hangman games. | `textformat.abc` |
| AW-WG-04 | Gaps | Tiered participation badge | Finish 5, 25 and 100 Gaps games. | `square.dashed` |
| AW-WG-05 | Word Relay | Tiered participation badge | Finish 5, 25 and 100 Word Relay games. | `arrow.triangle.2.circlepath` |
| AW-WG-06 | Word Search | Tiered participation badge | Finish 5, 25 and 100 Word Search games. | `magnifyingglass` |
| AW-WG-07 | Crossword | Tiered participation badge | Finish 5, 25 and 100 Crossword games. | `square.grid.3x3.fill` |
| AW-WG-08 | Played All Seven | Completion badge | Finish at least one game of each of the seven word games. | `gamecontroller.fill` |
| AW-WG-09 | Perfect Game | Tiered participation badge | Finish 1, 10 and 25 [perfect games](../../GLOSSARY.md) across all word games: no wrong answer or miss; Timed Quiz also needs 10 correct, Word Relay a chain of 20. | `star.square.fill` |

A quit game has no record and counts for nothing. Perfect Game is separate from AW-LX-08 Perfect Round (Practice and Vocabulary Enricher rounds).

## Required family expansion before implementation

- AW-CR-01/02/03: enumerate the actual versioned required lesson/topic/unit IDs. AW-CR-04–AW-CR-09 are the six explicit level badges; AW-CR-10 checks all six and the adopted course completion matrix, never optional specialist badges or an arbitrary XP threshold.
- AW-EF-06: instantiate “Grammar in Use — {objective label}” against reviewed EF child IDs. Coverage includes nouns, pronouns, verbs, adjectives, adverbs, articles/determiners, prepositions, conjunctions/interjections; subjects/predicates/objects/complements; word order/questions/negatives/imperatives/sentence boundaries; agreement/auxiliaries; phrase/clause types; tense/aspect, modals, comparison, gerunds/infinitives, conditionals, passive/reported speech and later cohesion/emphasis/register. Exact child boundaries are editorial work, not 30 invented ready lessons. AW-EF-01–AW-EF-05 completion requires each strand's full reviewed set, not merely currently installed fragments.
- AW-LE/AW-CV/AW-IV/AW-CM/AW-AR/AW-WR/AW-TR skill families: enumerate objective/target/sense-set, source modality, level, independent and delayed criteria, eligible content versions and actual assessment capability. Written/typed success cannot instantiate an audio-specific learning award. Named framework recall (PREP/STAR/etc.) never substitutes for task success.
- AW-C-02/03/04 and AW-CV-01/AW-IV-01: listed threshold values are adopted initial tiers; resolve meaningful sessions, local-date boundaries, clock/travel, repeats and Freeze/Repair before activation. Higher tiers include lower milestone history but create no extra currency unless separately approved.
- Overlapping descriptions (e.g. First Practice, First Lesson and Teacher Practice Completed on one occasion) may all be historically true. Group their presentation and ledger identity; the adopted Type column determines badge versus plain milestone; any future reclassification requires an explicit catalog revision. Do not assume 68 simultaneous collectible goals or 68 separate celebrations.

## Operational milestones and indicators: not new collectible badges

| ID | Existing/planned event or indicator | Rule / meaning |
| --- | --- | --- |
| SYS-01 | Daily active-time goal reached | Actual eligible engaged time reaches learner setting; not a proficiency claim or automatic daily-plan bonus. |
| SYS-02 | Daily activity goal reached | Defined selected activity goal completes; exact goal composition comes from the reviewed daily plan. |
| SYS-03 | Daily plan completed | Eligible reviewed plan completes; can link AW-C-04 and existing bonus once. Does not require full time target. |
| SYS-04 | XP level reached | Participation XP crosses a defined threshold; full threshold curve/names/cap are currently undecided. No invented “Level 100” or CEFR equivalence. |
| SYS-05 | Streak continuity/protection state | Distinguish actual eligible practice dates from Freeze/Repair continuity; AW-C-03 may reference it without fabricating learning activity. |
| SYS-06 | Freeze consumed | Inventory/continuity transaction, not a skill badge or practice event. One protected item per missed date under final date rules. |
| SYS-07 | Streak repaired | Explicit permitted purchase restores continuity for a one-to-seven-day gap; no backfilled skill/attendance; cooldown remains unresolved. |
| SYS-08 | Weekly progress summary | Private recap of actual participation/skill evidence and next focus; informational, no automatic award just for opening it. |

## Approved prototype economic inventory

These values are copied from [approved UI/UX economy](ui-ux-design.md#rewards-and-prototype-economy); adjustable prototype approval is not implementation. The badge catalog adds no currency.

| Event/tool | XP | Gold | Status / restriction |
| --- | ---: | ---: | --- |
| Eligible exercise or rated vocabulary review completion | +10 | +2 | Approved prototype; correction/self-review and event deduplication required. |
| Eligible speaking task with self-review | +30 | +6 | Approved prototype; nested exercise/speaking rewards must not double count. |
| Daily-plan completion bonus | +25 | +10 | Approved prototype; once per eligible daily-plan event, not per badge or time target. |
| Hint after three daily free hints | 0 | -2 | Approved prototype optional aid; free explanation/correction/retry/accessibility remains available. |
| Extra worked example | 0 | -4 | Approved prototype optional aid; does not gate free core teaching/correction. |
| Freeze item | 0 | -20 | Approved prototype purchase; no skill claim. |
| Repair per missed day, maximum seven days | 0 | -30 | Approved prototype purchase; explicit cost/remaining balance, cooldown unresolved. |
| Eliminate an answer option | 0 | Price undecided | Optional gold aid already desired; cannot be enabled without an explicit price/confirmation decision. |

First eligible completion uses full prototype rewards; one meaningful repeat that local date uses half XP/gold; further practice earns no additional gold under existing policy, with XP/meaningful-repeat/rounding/nested identity details requiring SC-T025 resolution. Fresh scheduled reviews retain eligibility. Wrong answers do not deduct XP/gold; no badge automatically pays, charges or unlocks a coach. No real-money purchase is in initial scope.

## States and assessment availability

Track not yet earned, earned, not yet available, insufficient evidence and supporting evidence unavailable after deletion. Eligibility and presentation are separate: a badge can be earned without playing animation, and disabled decoration cannot change rewards. Keep historical completion distinct from currently supported skill; final deletion/invalidation/currency-reversal policy is unresolved and cannot justify resurrecting private media or automatic debt.

Do not add rewards for installing the app, choosing a mascot, adding a provider key, spending money/gold, consuming AI calls, sharing privately held work, watching an unverified external link or merely opening Progress. This adopted catalog recognizes learning activity/evidence rather than those setup/consumption events.

## Review gates, ownership and source map

The owner completed catalog selection before authorizing the visual proposal. SC-T025 now refines unresolved eligibility/event/overlap/date/deletion details and bounded implementation children against the adopted catalog; SC-T024 owns evidence/Progress integration; SC-T040 audits coverage and honest availability. Qualified educators validate the learning rubrics before activation. Do not reopen all 68 families for selection or reclassify badges/milestones without a subsequent owner change. No implementation ticket is marked done and no actual award is created by adoption.

Before a family can be active, record its canonical ID/display name/category/type, reviewed rule/version and target/threshold/content set, modality/support, prerequisite capability, deduplication/event identity, assessed-versus-participation claim, permitted evidence state, actual XP/gold rule (none extra by default), deletion behavior, test IDs and publication/review state. Unknown values remain explicit blockers, not defaults inferred by the implementing AI.

- [Adopted celebration and delivery design](celebrations-badges-and-rewards.md): use visual system v1 for production; the earlier seven-item table is the historical starter subset, not the complete catalog.
- [INTRO-01](../history/v1/product-specification/introductions-learning-loop.md) and [IL protocol](../history/v1/testing/introductions-learning-acceptance.md): AW-P-02, AW-LE-01/03.
- [English Foundations](english-foundations.md) and [EF checks](../history/v1/testing/english-foundations-acceptance.md): AW-EF families and prerequisite grammar evidence.
- [Seven trainer methods](../history/v1/product-specification/specialized-trainers.md) and [TR checks](../history/v1/testing/specialized-trainer-acceptance.md): AW-TR families; source for applicable comprehension, questioning, business, delivery and creative criteria.
- [Course/practice boundaries](../history/v1/product-specification/learning-path-and-practice.md) and [CP/RW checks](../history/v1/testing/course-practice-and-rewards-acceptance.md): coach-invariant course completion, actual conversation/interviews, honest rewards and no duplicate payment.
- [Curriculum outline](english-curriculum.md) and [communication track](../history/v1/product-specification/communication-training.md): required versioned content/mapping and reviewed practical communication tasks; these outlines alone cannot establish availability.

Adopted catalog completeness here means every current reward/achievement domain is accounted for, including known gaps. It does not settle authored course quantities, badge artwork, XP threshold curves, later capability release timing or reviewed universal mastery scores. All app, ledger, content-publication and learner execution remains NOT_RUN.

## Adopted visual system

Owner adopted this entire catalog and then adopted [the illustrated achievement-seal visual system](achievement-visual-design.md). Its circle/shield/hexagon shells, category palette, seven trainer signatures, all 68 subject mappings, tier/state handling and milestone/metric presentation govern every award family and its future instances. Per-lesson/topic/unit milestones remain progress checkpoints; XP/gold/operational indicators remain metrics rather than collectible seals. Production asset generation, Figma work and runtime verification are subsequent tasks; exact instance counts and capability/evidence gates remain explicit.
