# Llama Model Download Manager

![Version](https://img.shields.io/badge/version-1.2-brightgreen) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE) ![License](https://img.shields.io/badge/license-GPL--3.0-blue)

[English](#english) · [繁體中文](#繁體中文)

## English

### Overview

A lightweight PowerShell CLI that extends Llama App and compatible llama.cpp Routers with flexible GGUF model discovery, quantization selection, sidecar downloads and download monitoring. It uses the existing Router API first and falls back to the native `llama download` command for exact file selection. Both use the existing model cache; the script does not directly modify it.

### Why this project?

| Current Llama App limitations | What this project offers |
|---|---|
| Limited built-in model discovery | Flexible Hugging Face repository selection |
| Incomplete quantization selection | Discover more GGUF quantizations (e.g. NVFP4) |
| Limited sidecar download selection | Select optional sidecar types |
| Limited per-file download information | Detailed progress, speed and ETA |
| Limited download recovery controls | Automatic reconnection and manual retry |
| No dedicated runtime profile selection interface | Custom model and sidecar profiles (planned) |

The goal is to complement Llama App, not replace it.

### Features

- **Model discovery:** Hugging Face repository IDs, URLs and quantization preselection.
- **Quantization selection:** exact GGUF filenames, AD/UD variants, split files, sizes, colored Router status and repository revision.
- **Sidecar management:** select mmproj, MTP, DFlash and other recognized types; request additional sidecars for existing models.
- **Download monitoring:** overall and per-file progress, speed and ETA.
- **Download recovery:** automatic reconnection, manual retry and monitoring different models in separate terminals.
- **Lightweight:** no additional PowerShell modules or separate model cache.

### New in v1.2 — Router first, exact-file fallback

| Mode | Selection and progress |
|---|---|
| Router | Unique filename match for the requested tag; existing SSE monitor |
| Exact CLI | Ambiguous or unknown tag; explicit filename using native CLI progress |
| Sidecar only | Select individual sidecar files without requesting main weights |

The menu displays full filenames (first shard plus count for split files), preserves AD/UD quantization labels and colors Router status: cyan downloading, yellow incomplete, green downloaded. A yellow `*` warns of predicted Cache ID collisions. The Router may strip custom prefixes after cache refresh; exact download does not fix that upstream limitation. Exact CLI requires `llama.exe` on PATH, and the script still checks Router availability at startup.

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'AtomicChat/Inkling-2-Mini-GGUF' -ListOnly
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'AtomicChat/Inkling-2-Mini-GGUF' -SidecarOnly
```

For local Router addresses, main-model cache status can be verified read-only against the current HF revision, exact filenames, byte lengths, GGUF magic and all split shards. Monitoring is unlimited by default (`-TimeoutMinutes 0`); positive values set an optional limit.

Add `-Details` to show all shard paths, predicted Cache IDs and status sources, or `-Verbose` to inspect Router request JSON before confirmation. See the [User Guide](docs/USER-GUIDE.md) for limitations.

### Screenshots

Illustrative CLI examples from v1.1; progress and speeds are simulated, not benchmark results. The v1.2 model selection layout is more compact and includes filenames and download methods.

<details open>
<summary>01 — Model selection</summary>

![Model selection](screenshots/01-model-selection.png)
</details>
<details>
<summary>02 — Sidecar selection</summary>

![Sidecar selection](screenshots/02-sidecar-selection.png)
</details>
<details>
<summary>03 — Download review</summary>

![Download review](screenshots/03-download-review.png)
</details>
<details open>
<summary>04 — Download monitor</summary>

![Download monitor](screenshots/04-download-monitor.png)
</details>
<details>
<summary>05 — Download completed</summary>

![Download completed](screenshots/05-download-completed.png)
</details>

### Quick start

1. Start Llama App or a compatible llama.cpp Router.
2. Download [Llama-Model-Download-Manager.ps1](Llama-Model-Download-Manager.ps1).
3. Open PowerShell in the script directory and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

Select the model, quantization and sidecars, then confirm the download.

Optional model preselection:

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'ggml-org/Qwen3.8-27B-GGUF:Q4_K_M'
```

The default Router address is `http://127.0.0.1:9931`. Custom Router addresses and optional `HF_TOKEN` metadata authentication are documented in the [User Guide](docs/USER-GUIDE.md). Downloads requiring an HF token have not been validated.

### Tested environment

| Component | Configuration |
|---|---|
| Device | ASUS ProArt GR1X |
| GPU | NVIDIA RTX Spark N1X |
| OS | Windows 11 ARM64 |
| PowerShell | 5.1.28000.3571 |
| Llama App | 0.15.0 |
| llama.cpp | b12826 |

Designed for compatible llama.cpp Router APIs, including standalone Routers. Standalone Router operation, Windows x64, PowerShell 7, Linux and macOS have not been independently validated.

### Roadmap

**Model Profile Manager (planned)**

Downloading sidecars does not necessarily activate them during inference. For example, a model may have mmproj, MTP and DFlash available while its preset selects DFlash for speculative decoding.

A separate utility within this repository is planned to create and switch runtime profiles using shared model weights, customize sidecar combinations (Standard, MTP, DFlash and optional vision), and manage context size and other preset parameters.

**Cross-platform support (under consideration)**

Python or other cross-platform implementations may be explored for Windows, Linux and macOS. The language and supported platforms remain subject to development and validation.

### Documentation

- [User Guide](docs/USER-GUIDE.md) — usage, options, authentication and troubleshooting
- [Changelog](CHANGELOG.md)
- [v1.2 Release Notes](RELEASE-NOTES.md)

### License

Copyright © 2026 Frank Wu. [GNU GPL v3.0](LICENSE). Independent, unofficial utility; not affiliated with the Llama App or llama.cpp maintainers.

---

## 繁體中文

### 專案簡介

**Llama Model Download Manager** 是輕量化 PowerShell CLI 工具，延伸 Llama App 與相容 llama.cpp Router 的模型管理能力，提供更彈性的 GGUF 模型探索、量化選擇、Sidecar 下載及下載監控。

優先使用既有 Router API；需精確指定檔案時使用原生 `llama download`。兩者沿用既有模型 Cache，程式不直接修改 Cache。

### 為什麼需要這個專案？

| Llama App 目前的限制 | 本專案提供的功能 |
|---|---|
| 內建模型探索範圍有限 | 彈性指定 Hugging Face Repository |
| 量化版本呈現不完整 | 探索更多 GGUF 量化版本（例如 NVFP4） |
| Sidecar 下載選擇有限 | 自由選擇 Sidecar 類型 |
| 個別檔案下載資訊有限 | 詳細進度、速度及 ETA |
| 下載恢復操作有限 | 自動重新連線與手動 Retry |
| 缺乏專用 Runtime Profile 選擇介面 | 自訂模型與 Sidecar 組合的 Profile 管理（TBD） |

本專案旨在補足 Llama App 的功能，而不是取代 Llama App。

### 主要功能

- **模型探索**：支援 Hugging Face Repository ID、網址及量化版本預選。
- **量化選擇**：列出完整 GGUF 檔名、AD/UD 變體、分割檔、容量、彩色 Router 狀態及 Repository Revision。
- **Sidecar 管理**：選擇 mmproj、MTP、DFlash 等 Sidecars，亦可對既有模型追加下載。
- **下載監控**：整體及個別檔案的下載進度、速度與 ETA。
- **下載恢復**：自動重新連線、手動 Retry，並可透過不同終端機監控不同模型。
- **輕量化設計**：不需額外 PowerShell 模組或獨立模型 Cache。

### v1.2 新功能 — Router First 與精確選檔

| 模式 | 選檔與監控 |
|---|---|
| Router | Tag 唯一匹配時使用 Router，保留 SSE 監控 |
| Exact CLI | Tag 有歧義或無法辨識時，指定完整檔名，由原生 CLI 顯示進度 |
| Sidecar Only | 只選擇個別 Sidecar 檔案，不要求主模型 |

單行選單保留完整檔名、AD/UD 量化變體及彩色下載狀態（青色 Downloading、黃色 Incomplete、綠色 Downloaded）；分割檔顯示第一個檔案及額外分割數。黃色 `*` 表示預測 Cache ID 衝突。Router 重掃 Cache 時可能移除自訂前綴，精確下載不代表能修復上游 Model ID 問題。Exact CLI 需 PATH 中可執行的 `llama.exe`；啟動時仍需 Router 連線。

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'AtomicChat/Inkling-2-Mini-GGUF' -ListOnly
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'AtomicChat/Inkling-2-Mini-GGUF' -SidecarOnly
```

本機 Router 可透過目前 HF Revision、精確檔名、Bytes、GGUF Header 及全部分割檔唯讀確認主模型 Cache 狀態。監控預設無時間上限（`-TimeoutMinutes 0`），可指定正整數設定上限。

使用 `-Details` 查看所有分割檔、預測 Cache ID 及狀態來源，或使用 `-Verbose` 在確認前查看 Router POST JSON。限制詳見[使用指南](docs/USER-GUIDE.zh-TW.md)。

### 操作畫面

請參考上方 [Screenshots](#screenshots)。五張為 v1.1 示範畫面，進度與速度為模擬數據，非效能測試結果。v1.2 選單已改為精簡單行，並顯示檔名與下載方式。

### 快速開始

1. 啟動 Llama App 或相容 llama.cpp Router。
2. 下載 [Llama-Model-Download-Manager.ps1](Llama-Model-Download-Manager.ps1)。
3. 在檔案所在目錄開啟 PowerShell 並執行：

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

依序選擇模型、量化版本及 Sidecars，確認後即可開始下載。

也可直接指定模型：

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'ggml-org/Qwen3.8-27B-GGUF:Q4_K_M'
```

預設 Router 位址為 `http://127.0.0.1:9931`。自訂 Router 位址及選用 `HF_TOKEN` 資訊查詢認證的方式，請參考 [使用指南](docs/USER-GUIDE.zh-TW.md)。需要 HF Token 才能下載的模型尚未驗證。

### 已驗證環境

| 項目 | 驗證環境 |
|---|---|
| Device | ASUS ProArt GR1X |
| GPU | NVIDIA RTX Spark N1X |
| OS | Windows 11 ARM64 |
| PowerShell | 5.1.28000.3571 |
| Llama App | 0.15.0 |
| llama.cpp | b12826 |

本工具依相容 llama.cpp Router API 設計，並非僅針對 Llama App。獨立 Router、Windows x64、PowerShell 7、Linux 及 macOS 尚未獨立驗證。

### 未來開發方向

**Model Profile Manager（TBD）**

下載 Sidecar 不代表推論時一定會啟用。例如，同一模型可同時具備 mmproj、MTP 與 DFlash，但 Runtime Preset 可能只選擇 DFlash 作為推論加速方式。

未來規劃於同一 Repository 加入另一個獨立工具，使用相同模型權重建立及切換 Runtime Profile，自訂 Sidecar 組合（Standard、MTP、DFlash 與選用視覺輸入），並管理 Context Size 及其他 Preset 參數。

**跨平台支援（TBD）**

未來將評估 Python 或其他跨平台實作方式，以支援 Windows、Linux 與 macOS。實作語言與支援範圍仍取決於後續開發及驗證。

### 相關文件

- [使用指南](docs/USER-GUIDE.zh-TW.md) — 完整操作、自訂參數、認證與疑難排解
- [版本紀錄](CHANGELOG.md)
- [v1.2 Release Notes](RELEASE-NOTES.md)

### 授權

Copyright © 2026 Frank Wu. 採用 [GNU GPL v3.0](LICENSE) 授權。本專案為獨立、非官方工具，與 Llama App 或 llama.cpp 維護團隊無隸屬關係。
