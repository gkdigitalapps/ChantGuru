# CG04C — Catalogue and compact practice controls

Baseline is user-reviewed CG04B, still based on the tagged CG03B Git checkpoint.

* Add Catalogue as the first tab, alongside Learn and Chant Along. The app
  continues to launch in Learn by default. The catalogue uses the loaded
  stotra metadata and only lists actual available content: Vishnu
  Sahasranamam, Purva Pithika. Tapping the selected stotra opens Learn at the
  last saved sloka. Both learning and chanting reference the same loaded
  stotra. No unsupported recordings or placeholder stotras are listed.
* Show the stotra name, without a dropdown, in Learn and Chant Along.
* In compact Learn, pair Speed and Practice time when learner pauses apply.
  Practice time changes to Your turn with the same countdown ring during a
  learner pause. Both tiles reserve stable geometry. In wide layouts the
  control remains in the existing speed/settings sidebar.
* Wording: "Tap a word to practice it". The practice panel still explains
  honestly that playback uses the containing pada until word times exist.
* Keep the CG04B sloka grid, adaptive verse sizing, repeat control, audio,
  text, all 89 phrase boundaries, and all existing playback behavior.
* Future script choices, multiple stotra loading and complete per-stotra
  progress migration remain separate work. This is the real catalogue for
  the currently loaded content, not a claim that future titles are available.

## MacBook Pro verification

1. Open the app directly into Learn. Sloka 16's four lines, word taps, grid,
   and repeat should be unchanged. Heading is no longer a dropdown.
2. Tap Catalogue. Only Vishnu Sahasranamam should appear, selected. Tap it to
   return to the same saved sloka. Chant Along uses the same selected stotra.
3. In Pada by pada, verify Speed and Practice time appear side by side. Play:
   timer changes into Your turn, countdown runs, and controls stay fixed.
   Verify Off, pause/resume, saved duration, word practice, full sloka.
4. Verify Chant Along single/range playback, highlight, scrolling and loop
   behavior. Test wide iPad layout and larger text when available.
