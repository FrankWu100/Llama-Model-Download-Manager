# Llama Model Download Manager v1.3

**Draft Model Support & Enhanced Cache Recognition**

v1.3 extends the lightweight PowerShell download manager beyond standalone GGUF models.

## What's new

### Draft and auxiliary-only repositories

- Detect artifact-only repositories through HF draft metadata or auxiliary filename conventions, including DFlash2.
- Show a dedicated selection screen with quantization, exact filenames, sizes and cache status.
- Use native exact-file downloads without requesting a standalone Router model.
- Verify downloaded artifacts against the current local HF snapshot.

### Sidecar cache recognition

- Show Downloaded for individual cached sidecar files in both normal sidecar selection and Sidecar Only mode.
- Reuse read-only exact-path, byte-length and GGUF magic checks; no full checksum or cache modification.
- Distinguish available files without assuming the Router will select that specific variant.

### Workflow improvements

- Remove empty intermediate sections from draft-only download review.
- Retain Router First, collision warnings, native exact-file fallback, unlimited monitoring, SSE reconnection and manual retry.

## Validation

Tested on ASUS ProArt GR1X / NVIDIA RTX Spark N1X / Windows 11 ARM64 / Windows PowerShell 5.1 / Llama App 0.15.0 / llama.cpp b12826.

- `z-lab/Qwen3.8-27B-DFlash2-GGUF`: actual Q4_K_M download to 100%, local verification, Downloaded status after restart of the script and cached-file reuse.
- `AtomicChat/Inkling-2-Mini-GGUF`: regression of all 17 main-model entries, AD-Q4_K status, collision warnings, individual DSpark and MMProj cache status in both selection modes.
- Other auxiliary-only repository layouts, split artifacts, long-duration monitoring and additional platforms have not been comprehensively tested.

## Known limitations

Exact download does not resolve upstream Router cache identity collisions. Local verification is limited to accessible current-revision files and does not calculate full cryptographic checksums. Detection uses available metadata and filename conventions, not a universal proof of runtime compatibility. Downloading a draft or sidecar does not activate it. Missed terminal SSE events may require quitting the monitor and checking Router status. Router connectivity is required at startup even for native exact downloads.

## Feature evolution

| Version | Focus |
|---|---|
| v1.0 | GGUF discovery, selection and SSE monitoring |
| v1.1 | Recovery, reconnection and improved reporting |
| v1.2 | Router-first exact selection and main-model cache recognition |
| v1.3 | Draft-only downloads and individual sidecar cache recognition |

## Roadmap

Phase 1 is complete. PowerShell remains the lightweight standalone edition for maintenance and bug fixes. Future Python development is planned for download parity, cache/library management, runtime profiles, benchmarks and cross-platform UI/packaging. Shared HF cache and native llama.cpp integration remain core principles.

[English guide](docs/USER-GUIDE.md) · [繁體中文使用指南](docs/USER-GUIDE.zh-TW.md) · [v1.2 release notes](docs/releases/v1.2.md)
