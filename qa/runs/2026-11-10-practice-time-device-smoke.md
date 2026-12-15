# Practice time and tab bar on physical devices

**Date:** 2026-11-10  
**Testers:** Codex (install and runner setup), owner (in-app iPad smoke check)  
**Build:** PolyGotAI v0.2.0 (2), locally signed Release from tag `v0.2.0` at `4473b4a`.  
**Environment:** Physical iPad (A16) on iPadOS 27.0.1. Paired iPhone 15 Plus was unavailable.

| Case | Covers | Result | Evidence |
|---|---|---|---|
| In-place iPad update and launch | Device setup | pass | Xcode installed the signed app. Device app info reported `0.2.0`, build `2`, and launch succeeded. |
| iPad lesson tab bar smoke | #9#AC1 (partial) | pass | The owner confirmed that the bottom bar hid inside a lesson and returned after going Back. |
| iPad lesson timer smoke | #9#AC2 and #9#AC6 (partial) | pass | The owner confirmed that the practice total increased after the timed lesson. Exact before and after totals were not supplied. |
| Tab bar hides and returns on every practice screen on both devices | #9#AC1 | blocked | iPadOS refused the isolated XCTest runner because all three free developer app slots were occupied. iPhone unavailable. |
| Stopwatch accuracy | #9#AC2 | blocked | Physical stopwatch run pending on both devices. |
| Idle pause and touch resume | #9#AC3 | blocked | No physical run. |
| Short and long background gaps | #9#AC4 | blocked | No physical run. |
| Force-quit recovery | #9#AC5 | blocked | No physical run. |
| Practice time in Progress and Today | #9#AC6 | blocked | The iPad smoke check covered the Progress total. Today, the full breakdown, and iPhone remain pending. |
| Record results | #9#AC7 | pass | This run records the install and blockers. |

The isolated build was compiled from tagged source with a separate app identifier. The runner failed before automated tests executed. The owner separately ran the iPad smoke check in the installed Release build. Device app info confirmed the Release build was installed and the separate app was absent. No learner data was reset and no live provider calls were made.

Local evidence is in `application/.build/v020-devices-zenwYd/`. The XCTest result and its diagnostics are local only.
