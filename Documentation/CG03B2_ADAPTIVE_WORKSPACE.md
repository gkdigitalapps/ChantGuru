# CG03B.2 — single learning workspace (private development)

Approved direction from 27 December: remove Library as a separate tab with only one stotra; Learn and Chant Along are the two tabs. Open directly to Learn at the last-viewed sloka. The provisional Telugu title remains స్తోత్ర సాధన. No mandatory deity imagery; text, controls, and navigation take precedence. Screen 4, production settings, future stotras, and full-stotra cross-section recitation remain deferred.

- Compact layout: title, current stotra and learning group, previous/next/sloka selector, generously sized Telugu text in a scrollable reading area, pinned playback and compact Speed/Repeat menus. Accessibility-size/short-window layouts scroll as a single page instead of clipping controls. Current stotra is a label, not a fake selector; a selector will become useful when another real package exists.
- Wide layout (available width at least 720 pt, height at least 440 pt, non-accessibility text size): persistent scrollable sloka list in the left panel with speed, repeat and learning mode underneath; selected sloka/word practice and playback at right. Native layout uses actual available width and dynamically scaled font; iPad should be tested in portrait, landscape and multitasking.
- Learning groups are configurable content, not hardcoded 20-verse ranges. Only verified-for-development Purva Pithika is present; one group covers printed 1–22 excluding omitted 6 (21 recited). Group members must partition the actual recorded slokas in original order. Future groups become selectable automatically when populated.
- Speed 0.5×, 0.75× and 1×; repeat 1/3/5/10. Full-sloka repeat repeats the entire selected verse; guided mode repeats each pada the chosen number with learner gaps; selected word still practises only the containing pada. Speed, repeat, learning style and word-practice gap preference persist locally. Changing settings restarts the selected scope on the next press; no fabricated word timings.
- No deity asset, no unlicensed recording bundle, no new dependencies. The exact audio is still privately imported from Files for development; if already imported, updating the existing simulator app should retain it.
- Chant Along retains the prior all/single/range continuous playback behavior and is where future complete-stotra chanting belongs.
- Does not implement independently localized menu/script preferences, multiple stotras, progress mastery, audio cleanup, word-level synchronization, or release clearance.

## Verification on MacBook Pro

1. Previous CG03B.1 source and app archived; old DerivedData reused. Foundation static regression (18), content static regression (11), Swift tests (10 expected if all pass), actual Xcode simulator build, and both resource byte comparisons.
2. Open iPhone 16e. Confirm Learn is default, only Learn and Chant Along tabs appear, verse text fits and controls are easily accessible. Play after importing exact Section 01 MP3 if required.
3. Choose sloka 5 then next, confirm printed 7/learning position 6. A group labelled 1–22 contains 21 actual slokas, with 6 absent. Make sure compact sloka sheet dismisses after selecting.
4. Change speed 0.5/0.75/1 and repeat 1/3/5/10; verify full and guided playback, selected word practice, pauses/pitch/voice quality, and preferences after relaunch. No claim of sample-precise cuts or pitch quality until listening.
5. On available iPad simulator or actual iPad, verify wide layout: side list scrolls, controls remain reachable, text large and centered in the reading pane, no clipping in landscape/portrait or large Dynamic Type. In compact split-window app, use compact layout.
6. Check Chant Along all/single/range and tab transitions. Do not commit/push before UX review.
