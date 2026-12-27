# Content schema contract

The verified section manifest is a proposed JSON Schema Draft 2020-12 format for a future aligned catalogue. It is platform-neutral. Structural schema validation alone cannot establish correct text, playback, licensing, or timing.

Additional semantic validators must require:
- Unique IDs and valid verse/phrase references; consistent verse and phrase order.
- Non-overlapping, positive phrase highlight intervals and all bounds within audio duration.
- Approved safe clip bounds cover the intended phrase; word timing and safe standalone clip are independently reviewed within the containing phrase and master audio. Null means unavailable: no word-level highlight or clip.
- Verified script text for each enabled language; consistent ID mapping across scripts.
- Audio file SHA-256 match and rights verified for release.
- Candidate acoustic timing files are separate and must never decode as verified release manifests.

Use a separate content revision whenever timing or transcript changes; never use an audio file with a mismatched hash.
