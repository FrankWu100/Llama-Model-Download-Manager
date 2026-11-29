# Changelog

## v1.3 — 2026-11-30

### Added

- Dedicated Draft / Sidecar Only repository detection and native exact artifact downloads, including DFlash2.
- Local artifact download verification and individual sidecar Downloaded status in both selection modes.

### Improved

- Streamlined artifact download review without empty intermediate sections.
- Bilingual feature evolution and Phase 2 Python roadmap; existing Router/SSE logic retained.

### Validation

- Consolidate tested development builds v1.2.2–v1.2.3: DFlash2 download and cache reuse, AtomicChat 17-model regression and individual DSpark/MMProj recognition on Windows ARM64.
- Phase 1 PowerShell feature milestone complete. See [v1.3 release notes](RELEASE-NOTES.md).

## v1.2 — 2026-11-29

- Restore colored Router status in the compact single-line model list: cyan Downloading, yellow Incomplete, green Downloaded; yellow cache collision marker.
- Consolidate development iterations v1.1.4–v1.1.7: exact filename grouping, AD/UD/custom quantization labels, unknown GGUF selection, split-file summaries, and Router-first routing with native exact-file fallback.
- Add Sidecar Only selection, `-ListOnly`, and `-Details`.
- Preserve Router POST model tags, existing sidecar type selection, and SSE monitoring/recovery.
- Warn about predicted cache identity collisions and shortened custom tags; exact CLI does not fix upstream cache identity.
- Update bilingual documentation; existing screenshots are labeled as v1.1 illustrations.
- Consolidate validated v1.2.1 development changes into v1.2: read-only main-model cache verification (revision, exact path, bytes, GGUF magic and all shards), including AD/UD and Exact CLI status recognition.
- Default monitoring timeout to unlimited (0); positive values remain supported. Keep existing request timeouts, SSE reconnect and manual retry.
- Validation: Windows ARM64 AtomicChat AD-Q4_K displayed Downloaded and existing main model + DSpark/MMProj completed via Router SSE. User approved consolidation. Full Exact CLI, long-duration monitoring and missed completion recovery remain unverified. See [v1.2 release notes](docs/releases/v1.2.md).

## v1.1

- Add automatic Router reconnection and manual download retry.
- Improve interrupted download recovery and HTTP error reporting.
- Improve model and sidecar status reporting, cached-file handling and completion summaries.
- Add Hugging Face revision and last-updated information.
- Update bilingual README, user guides and illustrative CLI screenshots.

## v1.0

- Initial release.
- GGUF repository discovery and quantization selection, including preselection.
- Interactive sidecar selection.
- SSE-based per-file and overall download monitoring, speed and ETA.
