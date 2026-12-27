# Product requirements — CG01A

## 1. Goal and audience

Chant Guru teaches stotras, slokas and mantras at the learner's own pace, starting with Vishnu Sahasranamam. It is not simply an audio player. The app should be usable by children with supervision, adults and older learners, with no assumed Sanskrit literacy or technical expertise. Keep the interface quiet, readable and respectful.

## 2. Core learning journey

Listen → Follow → Repeat → Remember.

| ID | Requirement | Acceptance |
|---|---|---|
| CG-R01 | Section-based learning and resume | Home offers resume and full teacher listening; returns to saved phrase and position after relaunch. |
| CG-R02 | Guided synchronized reading | Current verified phrase is highlighted, previous and upcoming text legible; timing follows player media time rather than wall clock. |
| CG-R03 | Accessible text and scripts | Devanagari, Telugu and Roman transliteration share stable identities; readable at larger sizes and on both iPhone and iPad. |
| CG-R04 | Teacher–learner practice | Play a phrase once, then silent learner turn; manual continuation by default. Optional configurable timed turn and repetition count. |
| CG-R05 | Word/range practice | Tap a token, or select a contiguous token range within a phrase. Pause continuous playback. Play the reviewed safe clip, or the original containing phrase if isolated pronunciation is unnatural. |
| CG-R06 | Personal review | Save selected word/range/phrase, choose review set, remove entries, and return to original source placement. |
| CG-R07 | Recall | First-word cue or hidden text, reveal on demand, self-assess remembered/needs practice. |
| CG-R08 | Playback | Play/pause, adjacent phrase, seek, loop and pitch-preserving speed; handle interruption gracefully. Never play follower responses. |
| CG-R09 | Offline operation | Once approved section content is present, no network, sign-in, microphone or account needed for learning. |
| CG-R10 | Progress and learning preference | Store resume location, selected script, text size, playback speed, repeat settings and self-assessment locally. |
| CG-R11 | Content quality | Every shipped transcript, script, phrase and word timestamp must be verified; no simulated alignment or inferred missing audio. |
| CG-R12 | Traditional preservation | Preserve the recited words and sandhi, respect established pause points; support contextual playback. |

## 3. Proposed navigation

Learn / Listen / Review. Practice, Word Selection and Recall are contextual flows from the active phrase. Mode changes retain the phrase ID and pause the prior operation. Provide a direct return to the current phrase when the user manually scrolls away.

## 4. MVP defaults proposed for approval

- Listening speed 1x; optional 0.75x, 0.9x, 1.25x, with pitch preservation.
- Three repetitions by default; options 1, 3, 5, 10.
- Manual learner turn by default; optional 3, 5 or 8 seconds. Never force timed advancement without user opt-in. Consider adaptive duration later.
- Regular and larger reading typography; automatic system appearance, with light/dark design validation.
- Local progress and review. No online account, pronunciation scoring, streaks, leaderboards, or mandatory microphone.

These are proposed defaults, not frozen UX decisions. The six design mockups from 27 Dec 2026 remain the visual starting point.

## 5. Release boundaries

Verify reusable audio rights and exact text before distribution. Section 01's uploaded teacher-only audio is authorized for private development work only at present; commercial redistribution/edits have not been independently verified. Do not treat its use in the prototype as a release license. Product name, store listing and bundle identifier require verification before public release.

## 6. Quality gates

- Correct Sanskrit and approved script renderings; no accidental changes of meaning or recitation.
- Phrase/word highlight corresponds to verified audio at seek, pause, resume and speed changes.
- No follower voice or clipped syllables at approved clips.
- Correct token selection with Indic script shaping and wrapping.
- Manual practice, optional timed turn, self-assessment and local resume.
- Test compact phone, large text, iPad portrait/landscape, light/dark mode, screen-reader focus and audio interruptions.
