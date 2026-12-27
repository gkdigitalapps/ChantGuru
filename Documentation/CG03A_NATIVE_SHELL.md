# CG03A.1 — native project shell (parallel to CG02)

## Scope
The roadmap permits native shell development in parallel with transcript/phrase review. The existing CG01 foundation remains unchanged; CG02A/B exact transcript and alignment remain OPEN. This is a private development build only.

- Universal SwiftUI app, provisional iOS/iPadOS 17+ and bundle ID com.gkdigitalapps.chantguru. iPhone portrait; iPad portrait and landscape; regular size class uses sidebar with adaptive content layouts.
- Learn, Listen and Review screens. The real shared Section 01 acoustic candidate JSON is bundled as an app resource; no lyric or word-level alignment is fabricated. Resume the selected segment, save/remove development review candidates, and choose any candidate segment.
- Teacher-only audio can be imported into Application Support from Files. Import must match the exact recorded byte size and SHA-256, then player duration is checked. No master recording is in Git or app resources.
- AVAudioPlayer for this initial private development playback; player currentTime drives numeric catalogue follow. Candidate loop/stop uses 25 ms polling and is not sample-accurate. Verified safe clip playback, pitch-preserving rates, synchronized text, learner turns, actual word selection, recall and accessibility acceptance remain follow-up work.
- Candidate catalogue decoding and boundary queries live in the local Swift Package ChantGuruCore. Unit tests run with Swift Package Manager. No external package dependencies.
- Existing CG01 files are not overwritten. A first Xcode simulator build and visual/device tests must run on the MacBook Pro before committing this milestone.

## Proposed baseline verification
1. Run foundation validation, native Swift package tests, and Xcode simulator build.
2. Install and launch on one iPhone and iPad simulator; verify layout and development notice.
3. Import the exact teacher-only file privately, verify playback and candidate selection. Test incorrect audio rejection, selection persistence and review list.
4. Inspect light/dark mode and orientation. No release authorization or alignment verified by building.
