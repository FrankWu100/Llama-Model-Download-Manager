# Llama Model Download Manager v1.2

## What's new in v1.2

- **Router-first downloads:** preserve AD/UD and other recognized custom quantization labels, group split GGUF files, and use Router SSE monitoring whenever the selected tag uniquely identifies a file group.
- **Exact-file fallback:** use the native llama CLI for ambiguous/unknown tags and Sidecar Only downloads; no separate model cache.
- **Improved model selection:** compact single-line filenames, sizes, download methods, colored status, predicted Cache ID collision warnings, `-ListOnly` and `-Details`.
- **Read-only main-model cache verification:** confirm current HF revision, exact repository-relative filenames, byte lengths, GGUF magic and every split shard. This improves Downloaded status for renamed AD/UD IDs, preset-backed models and Exact CLI files without guessing from collapsed IDs. Local fallback only applies to local Router addresses.
- **Unlimited monitoring by default:** `-TimeoutMinutes 0` disables the overall monitoring deadline; a positive value retains an optional time limit. Existing SSE reconnection, manual retry and request timeouts are unchanged.

## Validation

Windows 11 ARM64 / PowerShell 5.1 / Llama App 0.15.0 / llama.cpp b12826. On AtomicChat Inkling-2-Mini, the development build v1.2.1 correctly displayed AD-Q4_K as Downloaded despite Router's Q4_K ID. A request selecting the already cached DSpark and MMProj completed with a Router-confirmed SSE event and the expected filenames, without additional transfer progress. The user approved this build for consolidation into v1.2.

## Known limitations

- Exact-file downloads do not resolve upstream Router Cache ID collisions or guarantee distinct inference identities.
- Local verification checks file size and GGUF magic, not a full cryptographic hash; older revisions and remote Router caches may not be recognized.
- Individual sidecar cache-status detection and recovery of a missed SSE completion event are not changed in this release. If the monitor remains open after a missed event, exit with Q/Ctrl+C and check Router status.
- Full Exact CLI end-to-end testing, split-shard verification across repositories, and long-duration unlimited monitoring remain pending.
- No automatic re-submission of a failed download is introduced.

## Usage

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

Optional finite monitoring limit:

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -TimeoutMinutes 180
```

[English guide](docs/USER-GUIDE.md) · [繁體中文使用指南](docs/USER-GUIDE.zh-TW.md)
