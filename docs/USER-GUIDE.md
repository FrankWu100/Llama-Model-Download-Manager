# User Guide — v1.1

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

The script lists recognized quantizations, file sizes, Router status, HF revision and update time. A unique matching quantization is preselected; otherwise select manually. Ambiguous file variants sharing a tag are rejected rather than guessed.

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

The monitor shows overall and per-file progress, speed and ETA. It reconnects automatically when the Router becomes available again. If manual recovery is needed, press R to retry the original request or Q to quit monitoring. Ctrl+C also exits monitoring without requesting cancellation of the Router download. No automatic Router restart, cache deletion or unconfirmed retry is performed.

| Status | Meaning |
|---|---|
| Downloaded | Router information indicates availability |
| Downloading | Active download reported |
| Incomplete | Incomplete download reported |
| Blank | Availability not confirmed |

Files without measurable progress are shown separately during download. Completion summaries use observed filenames and Router-reported sidecar types when available. Completion is Router-confirmed, not an independent integrity check.

## Command-line options

| Option | Default | Purpose |
|---|---|---|
| `-Repo` | Interactive | Repository ID, URL or ID with quantization |
| `-Router` | `http://127.0.0.1:9931` | Router base URL |
| `-PollSeconds` | 3 | Normal status polling interval in seconds |
| `-TimeoutMinutes` | 180 | Monitoring timeout in minutes |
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

The script uses this token only for Hugging Face repository metadata requests. Actual downloads are managed by the Router and may require separate authentication. Setting the token here does not update the environment of an already-running Router or Llama App.

Remove the token after use:

```powershell
Remove-Item Env:HF_TOKEN
```

Do not share real tokens or commit them to Git. **Downloads of models requiring an HF token, including private and gated models, have not been validated.**

## Technical notes and limitations

The script obtains repository metadata through the Hugging Face API and communicates with the Router using `GET /models`, `POST /models` and `GET /models/sse`. The Router manages file selection, downloads, storage and inference; the script does not directly scan or modify the cache.

Speed and ETA are estimated from recent SSE progress events. Only files with measurable progress contribute to transfer totals. Cached files may not emit progress; missing events do not necessarily mean a stalled download. Sizes and speeds use decimal GB and MB/s.

Discovery depends on recognized GGUF filenames. Model file size is not runtime memory usage. HF revision refers to repository metadata, not verified local revision. Downloaded sidecars are not necessarily active during inference; runtime profile management is planned, not implemented.

## Troubleshooting

| Symptom | Action |
|---|---|
| Router unavailable | Start Llama App or compatible Router and check the address |
| HF 401/403 | Check repository permissions and authentication |
| No recognized quantization | Check repository filenames and model instructions |
| Speed or ETA shows `--` | Wait for additional SSE events |
| SSE disconnected | Wait for automatic reconnection |
| HTTP 400 — already exists | Check model status; restart Llama App if needed, then retry |
| Download interrupted | Restore Router connectivity and retry when offered |
| Monitoring timeout | Rerun the script to monitor the existing download |

Check Router status manually:

```powershell
Invoke-RestMethod http://127.0.0.1:9931/models
```
