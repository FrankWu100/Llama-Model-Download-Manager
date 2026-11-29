# Llama Model Download Manager

![Version](https://img.shields.io/badge/version-1.3-brightgreen) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE) ![License](https://img.shields.io/badge/license-GPL--3.0-blue)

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

| Area | Capabilities in v1.3 |
|---|---|
| Model discovery | Hugging Face IDs and URLs, quantization preselection, AD/UD and custom tags, split GGUF groups |
| Downloads | Router-first selection, native exact-file fallback, individual sidecars, dedicated draft-only repository workflow |
| Cache recognition | Read-only checks of current-revision main models, draft artifacts and individual sidecars; colored status and collision warnings |
| Monitoring & recovery | Router SSE overall/per-file progress, speed, ETA, automatic reconnection, manual retry, unlimited monitoring by default |
| Lightweight design | No extra PowerShell modules, no separate cache; uses existing Router and native llama CLI |

### Feature evolution

| Version | Focus | Key additions |
|---|---|---|
| v1.0 | Foundation | GGUF discovery, quantization and sidecar selection, SSE progress, speed and ETA |
| v1.1 | Reliability | Automatic reconnect, manual retry, improved status and completion summaries, HF revision information |
| v1.2 | Exact downloads & cache | Router-first matching, AD/UD and split GGUF, exact CLI and Sidecar Only, cache collision warnings, main-model cache verification, unlimited monitoring |
| **v1.3** | **Draft & sidecar management** | **Draft-only repositories (including DFlash2), individual sidecar cache status, verified artifact downloads, streamlined review** |

### Download modes

| Mode | Selection and progress |
|---|---|
| Router | Unique filename match for the requested tag; existing SSE monitor |
| Exact CLI | Ambiguous or unknown main-model tag; explicit filename and native progress |
| Sidecar Only | Select individual sidecar files without requesting main weights |
| Draft / Sidecar Only repository | Dedicated artifact list; exact native download without a main-model request |

The menu displays exact filenames, sizes and status. A yellow `*` warns of predicted Cache ID collisions: Router may strip custom prefixes after refresh, and exact download does not resolve that upstream limitation. Exact CLI requires `llama.exe` on PATH; Router connectivity is still required at startup.

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'z-lab/Qwen3.8-27B-DFlash2-GGUF'
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'AtomicChat/Inkling-2-Mini-GGUF' -SidecarOnly
```

For local Router addresses, cache recognition checks the current HF revision, exact relative filenames, byte lengths, GGUF magic and all main-model/artifact split shards. It does not calculate full checksums or alter files. Use `-ListOnly` to preview models, `-Details` to show paths and status sources, or `-TimeoutMinutes 180` to set a finite monitoring limit. See the [User Guide](docs/USER-GUIDE.md) for limitations.

### Screenshots

Illustrative CLI examples from v1.1; progress and speeds are simulated, not benchmark results. The current v1.3 layout is more compact and includes filenames, methods and per-artifact cache status.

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

v1.3 completes Phase 1, the PowerShell feature-development milestone. The standalone script remains available for maintenance and bug fixes. Planned work will prioritize a Python implementation that shares the existing Hugging Face cache and native llama.cpp integration.

| Phase | Scope | Status |
|---|---|---|
| 1 | PowerShell Download Manager | Completed in v1.3 |
| 2 | Python Download Manager port; missed SSE completion recovery | Next |
| 3 | Model Library & Cache Manager | Planned |
| 4 | Runtime Profile Manager (shared weights, sidecar combinations and presets) | Planned |
| 5 | Benchmark Manager (throughput and draft acceptance) | Planned |
| 6 | Interactive TUI / GUI and cross-platform packaging | Planned |

Downloading a sidecar does not activate it during inference. Runtime profile management, cache deletion and benchmark automation are future features, not part of v1.3.

### Documentation

- [User Guide](docs/USER-GUIDE.md) — usage, options, authentication and troubleshooting
- [Changelog](CHANGELOG.md)
- [v1.3 Release Notes](RELEASE-NOTES.md)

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

| 分類 | v1.3 功能 |
|---|---|
| 模型探索 | Hugging Face ID／網址、量化預選、AD/UD 與自訂 Tag、分割 GGUF |
| 下載管理 | Router First、原生精確選檔、個別 Sidecar、獨立 Draft Repository |
| Cache 辨識 | 唯讀核對目前 Revision 的主模型、Draft 與個別 Sidecar；彩色狀態及 ID 衝突警告 |
| 下載監控與恢復 | Router SSE 整體／個別進度、速度、ETA、自動重連、手動 Retry、預設無時間上限 |
| 輕量化 | 不需額外 PowerShell 模組或獨立 Cache，沿用 Router 與原生 llama CLI |

### 版本功能演進

| 版本 | 開發重點 | 主要新增功能 |
|---|---|---|
| v1.0 | 基礎下載 | GGUF 探索、量化與 Sidecar 選擇、SSE 進度／速度／ETA |
| v1.1 | 穩定性 | 自動重連、手動 Retry、改善狀態與完成摘要、HF Revision 資訊 |
| v1.2 | 精確下載與 Cache | Router First、AD/UD、分割 GGUF、Exact CLI、Sidecar Only、ID 衝突警告、主模型 Cache 驗證、無限監控 |
| **v1.3** | **Draft 與 Sidecar 管理** | **獨立 Draft Repository（含 DFlash2）、個別 Sidecar Cache 狀態、Artifact 下載驗證、精簡確認流程** |

### 下載模式

| 模式 | 選檔與監控 |
|---|---|
| Router | Tag 唯一匹配時使用 Router，保留 SSE 監控 |
| Exact CLI | 主模型 Tag 有歧義或未知時，指定完整檔名，使用原生進度 |
| Sidecar Only | 只選擇個別 Sidecar 檔案，不要求主模型 |
| Draft / Sidecar Only Repository | 專用 Artifact 選單，不要求主模型，直接原生精確下載 |

選單顯示完整檔名、容量及狀態；黃色 `*` 代表預測 Cache ID 衝突，精確下載不會修復 Router 重掃時縮短 Tag 的上游限制。Exact CLI 需要 PATH 中的 `llama.exe`；啟動時仍需 Router 連線。

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'z-lab/Qwen3.8-27B-DFlash2-GGUF'
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'AtomicChat/Inkling-2-Mini-GGUF' -SidecarOnly
```

本機 Router 的 Cache 辨識會唯讀核對目前 HF Revision、精確相對檔名、Bytes、GGUF Header 及主模型／Artifact 的全部分割檔，不計算完整雜湊、不修改檔案。使用 `-ListOnly` 預覽模型、`-Details` 查看路徑及狀態來源，或以 `-TimeoutMinutes 180` 指定監控上限。限制詳見[使用指南](docs/USER-GUIDE.zh-TW.md)。

### 操作畫面

請參考上方 [Screenshots](#screenshots)。五張為 v1.1 示範畫面，進度與速度為模擬數據，非效能測試結果。v1.3 目前選單為精簡單行，顯示檔名、下載方式及個別 Artifact 狀態。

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

v1.3 完成 Phase 1 PowerShell 功能開發里程碑；獨立腳本保留供後續維護與 Bug Fix。未來以 Python 版本為主要開發方向，維持原生 llama.cpp 整合及共用 Hugging Face Cache。

| 階段 | 開發範圍 | 狀態 |
|---|---|---|
| 1 | PowerShell Download Manager | v1.3 完成 |
| 2 | Python Download Manager 移植與遺失 SSE 完成事件恢復 | 下一階段 |
| 3 | Model Library & Cache Manager | 規劃 |
| 4 | Runtime Profile Manager（共用權重、Sidecar 組合及 Preset） | 規劃 |
| 5 | Benchmark Manager（速度及 Draft Acceptance） | 規劃 |
| 6 | 互動 TUI／GUI 與跨平台打包 | 規劃 |

下載 Sidecar 不等於推論時已啟用。Runtime Profile、Cache 刪除及 Benchmark 自動化皆為未來功能，不屬於 v1.3。

### 相關文件

- [使用指南](docs/USER-GUIDE.zh-TW.md) — 完整操作、自訂參數、認證與疑難排解
- [版本紀錄](CHANGELOG.md)
- [v1.3 Release Notes](RELEASE-NOTES.md)

### 授權

Copyright © 2026 Frank Wu. 採用 [GNU GPL v3.0](LICENSE) 授權。本專案為獨立、非官方工具，與 Llama App 或 llama.cpp 維護團隊無隸屬關係。
