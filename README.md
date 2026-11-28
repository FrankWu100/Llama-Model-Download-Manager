# Llama Model Download Manager

![License](https://img.shields.io/badge/license-GPL%20v3-blue) ![Language](https://img.shields.io/badge/language-PowerShell-5391FE) ![Version](https://img.shields.io/badge/version-1.0-brightgreen)

Copyright © 2026 Frank Wu · Licensed under GNU GPL v3. See [LICENSE](LICENSE).

[English](#english) · [繁體中文](#繁體中文)

## Screenshots / 實際操作畫面

**Model selection / 模型選擇**

![Model selection / 模型選擇](screenshots/01-model-selection.png)

**Sidecar selection / 附加模型選擇**

![Sidecar selection / 附加模型選擇](screenshots/02-sidecar-selection.png)

**Download review / 下載確認**

![Download review / 下載確認](screenshots/03-download-review.png)

**Download monitor / 即時下載進度**

![Download monitor / 即時下載進度](screenshots/04-download-monitor.png)

## English

A lightweight PowerShell CLI frontend for Llama App and compatible llama.cpp Routers. Discover Hugging Face GGUF models, select quantizations and sidecars, and monitor downloads without running another inference engine or accessing the model cache.

### Features

- Accept Hugging Face repository IDs, URLs, and `owner/repo:quant` identifiers.
- List recognized GGUF quantizations, disk sizes and Router status; preselect a matching, unambiguous quantization.
- List sidecar types and candidate files; delegate exact file selection to the Router.
- Submit download requests or monitor an existing download.
- Display overall and per-file progress, 40-character progress bars, two-decimal percentages, estimated speed and ETA.
- No additional PowerShell modules, cache scanning, cache modification or persistent environment changes.

### Requirements and quick start

Windows PowerShell, a running Llama App or compatible llama.cpp Router with `/models` and `/models/sse` support, and internet access to Hugging Face. Download the script and run it from its directory:

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

To preselect a quantization:

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'ggml-org/Inkling-2-Mini-GGUF:NVFP4'
```

The execution-policy override applies only to the launched PowerShell process. Review the script before running it.

### Usage

1. Start Llama App or a compatible llama.cpp Router. The default Router address is `http://127.0.0.1:9931`. The script checks `GET /models` before prompting for a model ID and exits with a Router-specific error if unavailable. Hugging Face metadata errors are reported separately.
2. Enter a repository ID such as `ggml-org/Inkling-2-Mini-GGUF`, a Hugging Face URL, or an ID with a quantization suffix such as `:NVFP4`.
3. Select a quantization by number. If the supplied suffix matches a unique variant (case-insensitive), press Enter to accept it or select another number. An unknown or ambiguous suffix does not become the default. Ambiguous file variants cannot be submitted by this script.
4. Select sidecars: Use Up/Down to move, Space to toggle, Enter to confirm, and Esc to cancel. Auto (the initial selection) delegates all defaults to the Router; None sends an empty sidecar array; checked types request those types explicitly. If keyboard interaction is unavailable, use the text fallback (D/N, comma-separated names or numbers). Recognized types are `mmproj`, `mtp`, `dflash`, `eagle3`, and `dspark`. Listed files are candidates, not a guarantee of what will be downloaded.
5. Review and confirm with `y`. If the model is already downloading, the script monitors that task instead of submitting new sidecar choices. An already listed ready model may require another confirmation.
6. Monitor progress. Press Ctrl+C to stop monitoring; the Router download is not cancelled by the script.

### Parameters

| Parameter | Default | Purpose |
|---|---|---|
| `-Repo` | Interactive | Repository ID, URL or ID with quantization |
| `-Router` | `http://127.0.0.1:9931` | Router base URL |
| `-PollSeconds` | `3` | Model status polling interval in seconds |
| `-TimeoutMinutes` | `180` | Monitoring timeout in minutes |
| `-Verbose` | Off | Show request and response details |

An existing `HF_TOKEN` is used for Hugging Face metadata requests only; the Router manages its own download access.

### Architecture and progress calculation

```mermaid
flowchart LR
    CLI[PowerShell CLI] -->|Metadata| HF[Hugging Face API]
    CLI -->|GET /models; POST /models| Router[Llama App / llama.cpp Router]
    Router -->|GET /models/sse| CLI
    Router -->|Manages downloads| Cache[Model storage]
```

The CLI never accesses model storage. The Router supplies actual file URLs and `done`/`total` byte counts through SSE. For each active file, speed is the byte difference divided by elapsed time across up to three effective event intervals. ETA uses the same estimated rate. The UI refreshes approximately every second, independently of SSE frequency. Waiting and stale thresholds are twice and four times the observed interval, with minimums of 5 and 10 seconds respectively. Stale rates are hidden; missing events do not prove that a download has stopped.

Overall progress and ETA cover observed files only. Cached files may not emit progress, and newly reported files may change the total. Disk sizes use decimal GB and speeds use decimal MB/s; disk size is not runtime memory usage. Filename recognition and sidecar support depend on repository naming and Router compatibility.

### Troubleshooting

| Symptom | Action |
|---|---|
| Router unavailable | Start Llama App or your llama.cpp Router and check `Invoke-RestMethod http://127.0.0.1:9931/models` (adjust the port if needed). |
| Hugging Face 401/403 | Verify repository permissions and authentication. |
| No recognized quantization | Inspect the repository filenames and instructions. |
| Speed or ETA shows `--` | Wait for at least two effective events per active file; sparse SSE updates are normal. |
| SSE disconnected | Status polling continues, but live file rates are unavailable. |
| Monitoring timeout | The Router may continue downloading; rerun the script to monitor. |

### Alternative Router / 替代 Router

Point `-Router` to a compatible llama.cpp Router when not using Llama App (example port; adjust to your configuration):

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Router http://127.0.0.1:8080
```

Llama App has been exercised during development. Standalone `llama serve` compatibility is expected from the API shape but has not been independently validated. This tool is unofficial and is not affiliated with the Llama App or llama.cpp maintainers.

### Release notes

**v1.0** — First numbered release, based on development v10.1. Includes quantization preselection, sidecar selection and event-based monitoring. The development build was exercised with Llama App; the renamed release package has not been independently retested. This is an independent, unofficial frontend.

---

## 繁體中文

Llama Model Download Manager 是 Llama App 與相容 llama.cpp Router 的輕量 PowerShell CLI 前端，可查詢 Hugging Face GGUF 模型、選擇量化版本與 Sidecar，並監控下載進度。不啟動額外推論引擎，也不存取模型 Cache。

### 主要功能

- 支援 Hugging Face Repository ID、網址及 `owner/repo:quant` 格式。
- 列出可辨識的 GGUF 量化版本、磁碟容量與 Router 狀態，並預選唯一符合的量化版本。
- 列出 Sidecar 類型及候選檔案，實際檔案由 Router 決定。
- 提交下載請求，或接續監控既有下載任務。
- 顯示整體與個別檔案進度、40 格進度條、兩位小數百分比、估算速度及剩餘時間（ETA）。
- 不需額外 PowerShell 模組，不掃描或修改 Cache，不永久變更環境設定。

### 系統需求與快速開始

需要 Windows PowerShell、已啟動且支援 `/models` 與 `/models/sse` 的 Llama App 或相容 llama.cpp Router，以及可連線至 Hugging Face 的網路。下載 Script 後，在檔案所在目錄執行：

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

也可直接指定預選量化版本：

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'ggml-org/Inkling-2-Mini-GGUF:NVFP4'
```

上述 Execution Policy 設定只影響此次啟動的 PowerShell 程序。執行前請先檢閱程式碼。

### 操作手冊

1. 啟動 Llama App 或相容的 llama.cpp Router，預設 Router 位址為 `http://127.0.0.1:9931`。Script 會先檢查 `GET /models`，成功後才要求輸入模型 ID；若 Router 無法連線則顯示專屬錯誤並結束。Hugging Face metadata 錯誤會另外顯示。
2. 輸入 Repository ID（例如 `ggml-org/Inkling-2-Mini-GGUF`）、Hugging Face 網址，或包含 `:NVFP4` 等量化後綴的 ID。
3. 輸入編號選擇量化版本。若指定版本唯一符合（不區分大小寫），可按 Enter 採用預選項目，或改選其他編號。不存在或有歧義的版本不會設為預選；有多個同名量化檔案變體時，Script 不會提交該版本。
4. 選擇 Sidecar：使用上下方向鍵移動、空白鍵勾選、Enter 確認、Esc 取消。Auto 為初始選項，所有預設交由 Router 決定；None 傳送空 Sidecar 陣列；勾選類型則明確指定。若終端機不支援鍵盤互動，退回文字選單（D/N、逗號分隔的名稱或編號）。可辨識類型為 `mmproj`、`mtp`、`dflash`、`eagle3`、`dspark`。列出的檔案是候選項，不代表一定會下載。
5. 確認下載資訊後輸入 `y`。若模型已在下載，直接監控既有任務，不重新提交 Sidecar 選擇；已就緒的模型可能需要再次確認。
6. 查看下載進度。Ctrl+C 只結束監控，Script 不會取消 Router 的下載。

### 參數說明

| 參數 | 預設值 | 用途 |
|---|---|---|
| `-Repo` | 互動輸入 | Repository ID、網址或含量化版本的 ID |
| `-Router` | `http://127.0.0.1:9931` | Router 基礎網址 |
| `-PollSeconds` | `3` | 模型狀態查詢間隔（秒） |
| `-TimeoutMinutes` | `180` | 監控逾時（分鐘） |
| `-Verbose` | 關閉 | 顯示請求與回應細節 |

若已有 `HF_TOKEN` 環境變數，僅用於 Hugging Face metadata 查詢；Router 自行管理下載存取權限。

### 技術架構與進度計算

架構如英文版圖示：CLI 透過 Hugging Face API 取得模型資訊，透過 Router 的 `GET /models`、`POST /models` 與 `GET /models/sse` 管理請求及監控；模型儲存完全由 Router 管理，CLI 不接觸 Cache。

SSE 提供實際檔案 URL 與 `done`／`total` bytes。每個下載中的檔案以最近最多三個有效事件間隔的容量差除以時間差估算速度，ETA 使用同一組速度。UI 約每秒更新，不受 SSE 固定頻率假設限制。等待及資料過期門檻分別為觀察間隔的兩倍與四倍，最低為 5 秒及 10 秒。過期速度會隱藏；未收到新事件不代表下載已停止。

整體進度及 ETA 僅涵蓋 SSE 已回報的檔案。已快取的檔案可能不回報進度，新增回報檔案可能改變總容量。容量使用十進位 GB，速度使用十進位 MB/s；磁碟容量不等於推論記憶體需求。檔名辨識與 Sidecar 支援取決於 Repository 命名及 Router 相容性。

### 疑難排解

| 狀況 | 處理方式 |
|---|---|
| Router 無法連線 | 啟動 Llama App 或相容 Router，執行 `Invoke-RestMethod http://127.0.0.1:9931/models` 確認（若連接埠不同請調整）。 |
| Hugging Face 401/403 | 確認 Repository 存取權限及認證。 |
| 無可辨識量化版本 | 查看 Repository 檔名及使用說明。 |
| 速度或 ETA 顯示 `--` | 每個下載中檔案至少需要兩次有效事件；SSE 更新較慢屬正常現象。 |
| SSE 中斷 | 繼續查詢模型狀態，但無法取得即時檔案速度。 |
| 監控逾時 | Router 可能仍在下載，可重新執行 Script 監控。 |

### 替代 Router 與授權

如使用獨立的 llama.cpp Router，可透過 `-Router` 指定實際網址及連接埠。Llama App 為開發期間的使用環境，獨立 `llama serve` 尚未實機驗證。此工具非官方產品，與 Llama App／llama.cpp 維護團隊無隸屬關係。

本工具依 **GNU GPL v3** 授權，著作權人為 **Frank Wu**；完整英文授權條款請見 [LICENSE](LICENSE)。

### 版本紀錄

**v1.0** — 首個正式編號版本，源自開發版 v10.1，包含量化預選、Sidecar 選擇與事件式進度監控。開發版已在 Llama App 環境測試；更名後的發行套件尚未再次獨立測試。本工具為非官方的獨立前端。