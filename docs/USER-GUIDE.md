# User Guide — v1.3

[README](../README.md) · [繁體中文](USER-GUIDE.zh-TW.md)

## Requirements and startup

Windows PowerShell, internet access to Hugging Face and a running Llama App or compatible llama.cpp Router are required. No extra PowerShell modules are needed. Standalone Routers must expose the required model management and SSE APIs; they have not been independently validated.

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

Review the script before running it. The execution policy override applies to the launched process only. The script checks Router availability before prompting and does not start the Router itself.

## Model selection

Enter a repository ID, URL or ID with a quantization suffix:

```text
ggml-org/Qwen3.8-27B-GGUF
https://huggingface.co/ggml-org/Qwen3.8-27B-GGUF
ggml-org/Qwen3.8-27B-GGUF:Q4_K_M
```

The script groups exact GGUF path stems, preserves recognized AD/UD quantization variants and displays filenames, sizes, download method, colored Router status and short HF revision. Split GGUF files are grouped. A unique matching quantization is preselected; otherwise select manually. Unknown tags remain selectable through Exact CLI.

## Download method selection

Router First mirrors the tag matcher in llama.cpp b12826 (commit [8e23278c7](https://github.com/ggml-org/llama.cpp/blob/8e23278c7/common/download.cpp#L770-L809)). A tag that uniquely matches the chosen GGUF group uses `POST /models`; ambiguous or unknown tags use the native CLI with exact repository-relative filenames.

For example, `AD-Q4_K` sends `{"model":"AtomicChat/Inkling-2-Mini-GGUF:AD-Q4_K","sidecars":[]}` when None is selected. `Q6_K` and `AD-IQ2_XXS` in that repository are ambiguous and use Exact CLI.

Exact CLI and Sidecar Only require `llama.exe` on PATH and use `llama download -hf REPO -hff FILE --no-mmproj`. Choose sidecar filenames explicitly. These commands use native progress, not Router SSE; a concurrent Router download for the same repository blocks this mode. Repositories with root `preset.ini` are refused in Exact CLI mode because the runtime may prioritize the preset. Review the printed commands before confirmation.

A yellow `*` indicates predicted Cache ID collisions. Custom tags may be shortened after cache refresh. Do not assume that downloading two files guarantees two distinct Router models, and verify file identity before loading or removing them. Main-model status preserves an exact Router Downloading/Incomplete result. For renamed, ambiguous or Exact CLI entries, the local fallback checks the current HF revision, exact repository-relative path, file byte length, GGUF magic and all split shards. It does not compute a cryptographic hash. Local fallback is limited to local Router addresses and respects LLAMA_CACHE, HF_HUB_CACHE, HUGGINGFACE_HUB_CACHE, HF_HOME and XDG_CACHE_HOME before the default user cache. Older revisions or inaccessible files may remain blank. Individual sidecar candidates are now checked against the local snapshot in both normal selection and Sidecar Only mode; a Downloaded label does not guarantee the Router will select that candidate.

## Draft / Sidecar Only repositories

For repositories containing only auxiliary artifacts, the script uses HF draft metadata (tags or architecture) or recognized filenames, including DFlash2, to select a dedicated artifact-only workflow. No standalone model request is sent. Select the quantization/file, review the native command and confirm. A successful local check reports `Artifact downloaded (local cache verified)`; otherwise verification may be unavailable. The startup Router check and native CLI restrictions still apply. Detection is heuristic and does not guarantee runtime compatibility.

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'z-lab/Qwen3.8-27B-DFlash2-GGUF'
```

Use `-ListOnly -Details` to inspect local status without downloading. Downloading a draft does not activate speculative decoding.

## Sidecar selection

| Type | Purpose |
|---|---|
| mmproj | Vision / image input |
| mtp | Multi-token prediction acceleration |
| dflash | Speculative decoding acceleration |
| eagle3 | Speculative decoding acceleration |
| dspark | Speculative decoding acceleration |

These are recognized filename types, not a guarantee of runtime support.

| Mode | Behavior |
|---|---|
| Auto | Router defaults; omit the sidecars field |
| None | Request main model only; does not delete existing sidecars |
| Custom | Request selected sidecar types |

Use Up/Down to move, Space to toggle, Enter to confirm and Esc to cancel. A text fallback accepts D (Auto), N (None), comma-separated names or numbers, or q to cancel. Listed candidate files are alternatives; the Router resolves the actual file.

## Download and recovery

Review and confirm the request. If the model is already downloading, the tool monitors it without submitting a duplicate request. Different models can be monitored in separate terminals.

For Router downloads, the monitor shows overall and per-file progress, speed and ETA. It reconnects automatically when the Router becomes available again. If manual recovery is needed, press R to retry the original request or Q to quit monitoring. Ctrl+C also exits monitoring without requesting cancellation of the Router download. No automatic Router restart, cache deletion or unconfirmed retry is performed.

| Status | Meaning |
|---|---|
| Downloaded (green) | Router availability or verified local main-model/artifact/sidecar cache |
| Downloading (cyan) | Active download reported |
| Incomplete (yellow) | Incomplete download reported |
| Blank | Availability not confirmed |

Files without measurable progress are shown separately during download. Completion summaries use observed filenames and Router-reported sidecar types when available. Completion is Router-confirmed, not an independent integrity check.

## Command-line options

| Option | Default | Purpose |
|---|---|---|
| `-Repo` | Interactive | Repository ID, URL or ID with quantization |
| `-Router` | `http://127.0.0.1:9931` | Router base URL |
| `-PollSeconds` | 3 | Normal status polling interval in seconds |
| `-TimeoutMinutes` | 0 | Unlimited monitoring; positive value sets a limit in minutes |
| `-ListOnly` | Off | List models without downloading |
| `-Details` | Off | Show all filenames, predicted Cache IDs and status sources |
| `-SidecarOnly` | Off | Select exact sidecar files only |
| `-Verbose` | Off | Additional request and diagnostic output |

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'ggml-org/Qwen3.8-27B-GGUF:Q4_K_M'
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Router http://127.0.0.1:8080
```

## Hugging Face authentication (optional)

Public repositories generally require no token. For private or gated repositories, obtain a read-access token at [Hugging Face](https://huggingface.co/settings/tokens) and obtain any required repository access approval.

Set the token in PowerShell before launching the script in the same session:

```powershell
$env:HF_TOKEN = 'hf_your_token'
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

The script uses this token only for Hugging Face repository metadata requests. Actual downloads are managed by the Router or native CLI and may require separate authentication. The native CLI inherits the process environment. Setting the token here does not update the environment of an already-running Router or Llama App.

Remove the token after use:

```powershell
Remove-Item Env:HF_TOKEN
```

Do not share real tokens or commit them to Git. **Downloads of models requiring an HF token, including private and gated models, have not been validated.**

## Technical notes and limitations

The script obtains repository metadata through the Hugging Face API and communicates with the Router using `GET /models`, `POST /models` and `GET /models/sse`. The Router manages normal downloads, storage and inference. Exact CLI delegates file selection to the native downloader with -hff. The script checks only specific local snapshot files read-only for main-model, draft and sidecar status; it does not modify the cache.

Speed and ETA are estimated from recent SSE progress events. Only files with measurable progress contribute to transfer totals. Cached files may not emit progress; missing events do not necessarily mean a stalled download. Sizes and speeds use decimal GB and MB/s.

Discovery depends on GGUF filename conventions; unknown tags are listed but not automatically sent to the Router. The selection matcher is based on b12826 source, not a server-provided dry-run API. Other builds may differ. DFlash2 Exact CLI download and cache reuse were validated; other exact fallback paths and post-restart custom-tag behavior have not been fully end-to-end validated. Model file size is not runtime memory usage. HF revision is repository metadata; local fallback checks that exact snapshot, not older revisions. Downloaded sidecars are not necessarily active during inference; runtime profile management is planned, not implemented.

The default unlimited monitor does not change Router download behavior. A missed terminal SSE event may leave the monitor waiting; exit with Q/Ctrl+C and verify Router status. Set a positive `-TimeoutMinutes` if a finite monitoring limit is preferred.

## Troubleshooting

| Symptom | Action |
|---|---|
| Router unavailable | Start Llama App or compatible Router and check the address |
| HF 401/403 | Check repository permissions and authentication |
| Unknown quantization | Review the exact filename and use Exact CLI if appropriate |
| Cache ID collision | Verify file identity before loading or removing; upstream limitation |
| Speed or ETA shows `--` | Wait for additional SSE events |
| SSE disconnected | Wait for automatic reconnection |
| HTTP 400 — already exists | Check model status; restart Llama App if needed, then retry |
| Download interrupted | Restore Router connectivity and retry when offered |
| Monitoring timeout | Rerun the script to monitor the existing download |

Check Router status manually:

```powershell
Invoke-RestMethod http://127.0.0.1:9931/models
```
