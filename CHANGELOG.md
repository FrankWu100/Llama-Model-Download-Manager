# Changelog

## v1.2 — 2026-11-29

- Restore colored Router status in the compact single-line model list: cyan Downloading, yellow Incomplete, green Downloaded; yellow cache collision marker.
- Consolidate development iterations v1.1.4–v1.1.7: exact filename grouping, AD/UD/custom quantization labels, unknown GGUF selection, split-file summaries, and Router-first routing with native exact-file fallback.
- Add Sidecar Only selection, `-ListOnly`, and `-Details`.
- Preserve Router POST model tags, existing sidecar type selection, and SSE monitoring/recovery.
- Warn about predicted cache identity collisions and shortened custom tags; exact CLI does not fix upstream cache identity.
- Update bilingual documentation; existing screenshots are labeled as v1.1 illustrations.
- Validation: Windows ARM64 selection output reviewed during development; user approved the v1.1.7 development build for promotion as v1.2. Full exact CLI and post-restart custom-tag flows remain unverified.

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
