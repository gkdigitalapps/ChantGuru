# Architecture proposal — CG01A

## 1. Platform and language

- Native Apple application using SwiftUI with a shared Swift domain package for iPhone and iPad.
- Use AVFoundation for local audio, pitch-preserving speed and media-time synchronization; exact API selection and interruption handling will be validated on the MacBook Pro.
- Proposed deployment target: iOS/iPadOS 17 or later, subject to review of desired device support. Provisional bundle identifier: com.gkdigitalapps.chantguru. Neither is registered nor frozen.
- Android later: reuse the content JSON contracts, content IDs, timing fixtures, catalogues and validation examples; implement native Android presentation/player.
- No backend or third-party SDK required for MVP.

## 2. Layers

```
Apple/ChantGuru        SwiftUI screens, navigation and presentation
Apple/ChantGuruCore    Domain types, content decoding/validation,
                       practice state, progress/review interfaces
Apple/Audio            Player adapter and media-time events (planned)
Shared/Schemas         Platform-neutral content contract
Content/Development    Candidate data, explicitly not shipping content
Content/Release        Verified, rights-approved content only (future)
Android/               Reserved for native Android implementation
Tests/                 Cross-platform content fixtures and validation
Documentation/         Requirements, decisions, evidence, roadmap
```

Separate the domain, player adapter, content decoder and local persistence. UI observes the player state without rewriting content or making audio cuts. Introduce interfaces at boundaries, not an elaborate framework.

## 3. Content identities and versioning

A section has stable stotra/section IDs and a content version. Audio has its own immutable identity, duration and full-file SHA-256. Verse, phrase and token IDs remain stable through script switches. Timing changes require a new content revision tied to a specific audio hash. Persist resume and review by stable IDs, not displayed words or array offsets.

The JSON Schema in Shared/Schemas is proposed. One section represents one teacher-only master; audio timing is integer milliseconds on the decoded media timeline. In the candidate catalogue, segment windows include short crossfades so successive windows may overlap by approximately 35 ms. They are not lyric timestamps. Approved phrase windows must be non-overlapping in final manifests, and approved word timing must lie within a validated phrase. Safe clip bounds are separate from highlight timing. Never fabricate or interpolate word timing into production.

## 4. Practice state

```
Idle -> TeacherPlaying -> LearnerTurn -> TeacherPlaying (repeat)
                                      -> Complete -> NextPhrase (manual)
```

Pause, resume, stop and interruption events are explicit. In manual mode, no countdown or automatic advance. The learner-turn timer, if enabled, starts when teacher playback completes. It is independent of media playback speed. Listening mode may auto-follow text, but selecting a word or entering practice pauses it.

## 5. Local state

Store preferences and progress on device behind a repository interface. Begin with small, versioned Codable records and atomic file writes (or system settings for simple preferences); evaluate a database only when warranted by collection/review scale. Keep no microphone recording or cloud identity in MVP. Do not store progress in the versioned read-only chant package.

## 6. Native UX

One adaptive iPhone/iPad design. Display the verse in authentic text, highlight the verified current token using background and underline without reflow. Keep phrase playback available when token audio is not safe. Preserve line wrapping and accessibility. iPad should use available width thoughtfully rather than simply enlarge a phone screen.

## 7. Verification strategy

Foundation tests validate candidate catalogue integrity and the schema shape. Future domain tests cover valid/invalid manifests, exact boundaries, playback state, review identity and persistence round trips. Native tests cover simulator/device playback, visual accessibility and interruptions. No native tests can be claimed at CG01A; Xcode is required on the MacBook Pro.

## 8. Repository/release strategy

Separate repository at ~/Developer/ChantGuru, initial main branch, private remote after user approval. Do not alter ShubaVela. Review and commit milestones, then tag and back up verified baselines. Put audio master recordings and release rights documents in controlled storage; only approved distribution assets enter the future release package.
