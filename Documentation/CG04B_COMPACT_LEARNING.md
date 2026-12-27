# CG04B — Compact learning workspace

Builds on user-validated CG04A (countdown). No change to audio, text, candidate
boundaries, word timing status, or audio rights.

* Sloka selection uses a calendar-style grid with actual printed numbers. In
  the current Purva Pithika, sloka 6 appears disabled and struck through; the
  selected sloka is highlighted. Section names are in the chooser rather than
  a permanent banner. The wide iPad sidebar also uses this number grid.
* Shared stotra picker in Learn and Chant Along lists only the currently
  installed Vishnu Sahasranamam. Underlying multi-stotra loading is not
  implemented yet; no mock entries or nonfunctional future content.
* Each sloka's longest pada determines a single font size for all four padas,
  with at most an 18% reduction at ordinary text sizes. Real word layout
  wraps only when needed and keeps word buttons individually tappable.
  Accessibility text sizes never shrink. Compact and wide reading views
  follow the active pada only when needed.
* Your turn tile beside the active stotra title (beside sloka navigation
  on wide layouts), with the existing countdown ring and no extra row.
* Pause presets: No pause, 2, 5, 7, 10 seconds. Default 5. Existing valid
  presets retained; other earlier 1–10s settings migrate to the nearest
  positive preset, ties round up. Unset preference defaults to 5, not Off.
  Off skips learner gaps and retains the selected number of repetitions.
  Pausing a running countdown then setting Off leaves playback paused; Play
  advances to the next clip. Setting a positive duration while paused
  starts a new paused countdown of that duration.
* Repeat icon beside Play; Off means one playback, not zero, while 3×/5×/10×
  preserve existing guided/full/practice repeat semantics. Chant Along loop
  and range playback are unchanged.
* Only Speed remains below mode selection for now. Do not add an inactive
  script picker; alternative scripts and broader stotra-scoped state remain
  follow-up milestones.

## Acceptance

1. Sloka 16: verify all four padas fit as single lines on iPhone 16e, including
   the final phrase; confirm no clipping and tap a word on the last pada.
   Other long verses must wrap naturally where necessary; small and large
   Dynamic Type and iPad layout still need visual checks.
2. Tap the sloka number, select 2 and 16; missing 6 is not selectable.
   Previous/next must still skip 6. Purva Pithika remains in selection sheet.
3. Guided mode: turn timer shows 2s, 5s, 7s, 10s and Off as selectable
   presets; countdown ring appears in the same tile without shifting layout.
   Off means no learner pause. Check restart, pause/resume, changing duration
   while paused, and saved preference after relaunch.
4. Repeat Off chants once per selected sloka/pada, other counts repeat as
   before. Test Full sloka and selected-word practice. Full sloka has no
   learner timer. Check speed remains functional.
5. Tap stotra selector on both tabs; only Vishnu Sahasranamam is listed.
   Chant Along selection, playback, scrolling, and Loop retain previous
   behavior. Original imported teacher audio remains byte-identical.

Native build and UI acceptance are performed on MacBook Pro before committing.
