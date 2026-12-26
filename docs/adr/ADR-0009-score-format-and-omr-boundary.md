# ADR-0009: Score formats and host-side OMR boundary (Audiveris)

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Music Theory & Fingering Engineer / Compliance
- **Related:** `PIANO_RECOGNITION_RESEARCH.md`, `LICENSE_AUDIT.md`, ADR-0002

## Context

OpenPianoVR needs scores with note timing and fingering. MIDI carries performance events
but no notation or fingering; MusicXML is the standard symbolic score representation.
Users will want to import PDFs/images, and Audiveris (AGPL-3.0, Java desktop) is the most
capable open-source OMR tool but cannot run inside the Android app and carries copyleft
obligations. Automatic fingering is planned for Phase 5.

## Decision

1. **Formats:** MusicXML is the primary score representation; MIDI is used for musical
   event playback/import; the internal **`.opvr` package** (versioned ZIP with manifest:
   schema version, title/provenance, MusicXML, normalised timeline events, fingering data,
   assets, licence metadata) is the app's portable distribution format for scores.
2. **Fingering separation:** fingering is stored in its own data section / MusicXML
   fingering elements and never inferred from MIDI. Verified/user-edited fingering is
   marked and never silently replaced by automatic suggestions.
3. **OMR boundary:** Audiveris runs only as an **optional separate host-side process**
   (GUI/CLI) converting PDF/image to MusicXML; no Audiveris code is linked, copied or
   bundled with the app. Any bundled host installer must keep processes separate and honour
   AGPL source/licence obligations. OMR output is untrusted/unverified until the user
   corrects it.
4. **App-side:** the app consumes `.opvr`/MusicXML/MIDI files; score correction and
   fingering assignment happen in Score Studio (host/desktop and/or in-app tools designed in
   Phase 5). The fingering engine (Phase 5) uses an ergonomic cost/DP model with hand-size,
   chords, crossings and position shifts; no neural model is required for MVP.
5. **Phase:** none of the Score Studio import/export/OMR features are implemented in this
   increment; formats and boundaries are fixed now to avoid later licence or schema debt.

## Consequences

- Clear licence separation protects the app from AGPL contamination while allowing users
  to use Audiveris externally.
- `.opvr` versioning/migration work is required when the format ships; schema version in
  manifest and validation on load are mandatory.
- Real-world OMR accuracy is imperfect; correction workflow and provenance fields are
  required product features, not optional polish.

## Alternatives considered

- **Embed Audiveris / link AGPL code in-app:** triggers AGPL obligations for the combined
  work and is impractical on Android; rejected.
- **Use only MIDI:** loses notation, fingering, hand assignment and score display; rejected.
- **Invent a custom binary score format only:** poor interoperability; MusicXML + `.opvr`
  wrapper gives standard interchange plus app conveniences.

## References

- MusicXML 4.0 (W3C Community Group): https://www.w3.org/2021/06/musicxml40/
- Audiveris: https://github.com/Audiveris/audiveris (AGPL-3.0)
- `docs/PIANO_RECOGNITION_RESEARCH.md`, `docs/LICENSE_AUDIT.md`, `docs/LICENSING_RESEARCH.md`
