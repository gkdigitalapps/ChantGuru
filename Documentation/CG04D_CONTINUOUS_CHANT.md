# CG04D — Continuous Chant Along

User-approved direction: remove All/Single/Range and the end selector. Start
from the beginning by default on each app launch; keep one continuous
scrolling reading view. The start position is intentionally session-only
and independent of Learn progress.

* Press Play to chant from the beginning, including the opening invocation.
* Tap any recorded sloka in the reading view to begin at its first pada and
  chant continuously through the recording end. Opening invocation is also
  tappable to return to the beginning. Intermediate headings are included
  naturally where present in the recording.
* Tap the Start at calendar to choose Beginning or a recorded sloka. Missing
  sloka 6 is disabled. Selecting an entry closes the sheet and starts
  playback immediately if the audio is imported. If not, retain the start
  position and offer the existing private audio import.
* The list always retains the entire text, so learners can select an earlier
  or later sloka. Existing active-pada highlighting and active-sloka scroll
  following remain. On return to Chant Along in the same app session the
  selected start is retained; on relaunch it defaults to Beginning.
* Existing restart button returns to the selected start without autoplay.
  Loop Off plays once to the end; Loop On repeats the chosen start-to-end
  clip. Choosing Beginning with Loop On repeats the entire recording.
* Keep Learn, Catalogue, content, teacher audio, speed and learner pause
  preferences, and saved learning position unchanged.

## Validation

1. Open Chant Along on a freshly launched app: Start at Beginning and full
   reading text. Play from the opening invocation.
2. Tap sloka 2 and then 16 during playback. Both should immediately begin
   at the appropriate candidate and continue through subsequent slokas.
   Scroll up and tap an earlier sloka; no end is set.
3. Choose a start sloka from the calendar, test disabled sloka 6, then
   Beginning. Check highlight and scroll follow the voice.
4. For fast end-of-recording validation choose sloka 22; with Loop Off it
   stops at the end; with Loop On it starts again from sloka 22.
5. Pause, Play and Restart must behave as before. Switching to Learn retains
   the saved sloka, learner settings and playback. Relaunch defaults Chant
   Along start to Beginning, not an old single/range selection.
6. Native Swift tests, app build and real visual/audio checks run on MacBook
   Pro. No audio edits, new text, release rights or Git commit in this patch.
