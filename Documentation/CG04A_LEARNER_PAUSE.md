# CG04A — Learner-controlled pause

Baseline: `3e3f73b5710533598a81d1514bffd72d68dd2a77`,
tag `chantguru-cg03b-learning-baseline`.

## Approved design

* In Pada by pada mode and word practice with learner pauses enabled, show
  Speed, Repeat and Pause together on compact devices. On wide layouts, use
  the existing control sidebar. Full sloka mode has no learner-pause control.
* Default 5 seconds; choices 1–10 seconds; no Auto mode.
* Persist the new duration by stotra identifier. All existing selections and
  preferences stay intact; broader per-stotra progress migration is deferred.
* The same pause tile displays "Your turn" with a shrinking circular countdown
  after the teacher finishes the phrase. The playback timeline is not shifted.
* During an active session the tile is read-only. Pause the main player to
  edit; while paused during a learner turn, choosing a different duration
  resets that turn's countdown to the new value but does not restart audio.
* No audible cue. Elapsed monotonic time controls the gap, not media duration
  or speed. Main Pause freezes the gap; Play resumes it.
* Existing audio bytes, text, acoustic candidate boundaries, highlighting
  implementation, and Chant Along behavior remain unchanged.
* Future reading script availability and selection are per stotra. Only
  Telugu is currently implemented; broader progress management and script
  content are separate milestones.

## Acceptance on MacBook Pro

1. On a fresh preference, select Pada by pada, confirm Pause 5s. Choose 3s,
   play sloka 2, verify teacher plays and "Your turn" counts 3, 2, 1.
2. Verify the timeline and buttons remain stationary throughout the turns.
   Main Pause must freeze the ring; Play must resume. Pause during a learner
   turn, select 10s, and verify the countdown is reset and remains paused.
3. Change the pause to 1s or 10s. Confirm that speed changes have no effect on
   the learner pause duration. Restart, select another sloka and relaunch:
   the selected duration persists. The last sloka is not changed by the patch.
4. Verify word practice with learner-pause toggle on; turn it off and the
   Pause tile disappears. Full sloka must remain continuous.
5. Verify Chant Along single/range selection, highlight, scroll, and loop
   remain as in CG03B. Verify existing imported audio still opens.
6. Check compact phone and iPad wide layout, larger text and dark mode.
   No new audio import or release permissions are requested.
