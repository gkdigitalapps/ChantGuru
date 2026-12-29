# Chant Guru • CG05

Vishnu Sahasranamam now has nine private development sections. The catalogue opens Learn. The section menu in Learn and Chant Along allows direct jumps. The left and right arrows in Learn cross section boundaries. Each section has its own bookmark, using the existing Section 01 preference key. Selecting a word plays its teacher phrase. Individual word times are unavailable.

| Section | Learn | Audio intervals |
| --- | --- | ---: |
| 01 | Purva Pithika, 21 recorded slokas | 89 |
| 02 | Mantra Viniyoga, six practice parts | 17 |
| 03 | Dhyanam, ten practice parts | 49 |
| 04 | Om and slokas 1–3 | 13 |
| 05 | Slokas 4–12 | 36 |
| 06 | Slokas 13–21 | 36 |
| 07 | Slokas 22–30 | 36 |
| 08 | Slokas 31–40 | 40 |
| 09 | Slokas 41–50 | 40 |

The accepted wording and timestamps are preserved. Practice parts are navigation groups. Section 02 uses blocks 1–3, 4–5, 6–9, 10–12, 13–15 and 16–17. Section 03 uses 1, 2–10, 11–20, 21, 22–29, 30–33, 34–37, 38–41, 42–45 and 46–49. Section 01 keeps its original audio-only opening and skips unrecorded printed verse 6. The teacher’s single ఓం in Section 04 stands alone. Section 09 retains విరతో and the break after భూః.

The acoustic catalogue describes candidate boundaries. The learning manifests carry the approved development text. No recording, standalone word clip or distribution permission is included in the app target. Each MP3 is verified by byte count and SHA-256 before use. Keep private media outside the repository.

## MacBook Pro checks

1. Check that Learn resumes the previous Section 01 selection. In the grid, printed verse 6 remains disabled. Chant Along should still include the audio-only opening.
2. Select 02, then 03. Try a full part, phrase mode, and the play icon beside a single phrase. Try 0.75× speed, a repeat and a learner pause. Revisit both sections to verify independent bookmarks.
3. Check Section 04 starts with one Om. Move from sloka 3 to 4, then back. In Section 05, test the second and third phrases of sloka 12, blocks 34 and 35, for a clean cutoff.
4. Check that Section 09 sloka 43 starts with రామో విరామో విరతో. Confirm highlights and playback at the final phrase of sloka 50.
5. In Chant Along open Start at. By default playback stops at the current section end. Enable Continue through Section 09 and start from sloka 40. Verify the transition into sloka 41. With looping enabled, playback returns to the chosen starting point after Section 09. Switching back to Learn restores the pre-advance section.
6. Reopen the app. Check the saved section and lesson, then test the wide iPad layout and larger text. These are listening and UI checks for the simulator or a device.

The installer runs the foundation and CG03B checks, CG05 phrase fingerprints, Swift tests including private PCM clip duration checks, an unsigned simulator build and a bundle audit. The private test runs only when CG_PRIVATE_AUDIO is set to the external recording directory. Run Tests/validate_cg05.py with that directory as an optional positional argument for a separate recording check.
