# 使用指南 — v1.3

[README](../README.md) · [English](USER-GUIDE.md)

## 系統需求與啟動

需要 Windows PowerShell、可連線至 Hugging Face 的網路，以及已啟動的 Llama App 或相容 llama.cpp Router。不需額外 PowerShell 模組。獨立 Router 需提供相關模型管理與 SSE API，目前尚未獨立驗證。

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

執行前請檢閱程式碼。Execution Policy 設定僅影響此次啟動的程序。程式會先檢查 Router 是否可用，不會自行啟動 Router。

## 模型選擇

可輸入 Repository ID、網址或含量化版本的 ID：

```text
ggml-org/Qwen3.8-27B-GGUF
https://huggingface.co/ggml-org/Qwen3.8-27B-GGUF
ggml-org/Qwen3.8-27B-GGUF:Q4_K_M
```

程式以完整 GGUF 路徑的主檔名分組，保留可辨識的 AD/UD 變體，列出檔名、容量、下載方式、彩色 Router 狀態及簡短 HF Revision。分割檔合併顯示。若指定量化版本唯一符合則預選，否則手動選擇；未知 Tag 仍可透過 Exact CLI 選擇。

## 下載方式選擇

Router First 依 llama.cpp b12826（commit [8e23278c7](https://github.com/ggml-org/llama.cpp/blob/8e23278c7/common/download.cpp#L770-L809)）的 Tag 匹配邏輯判斷。Tag 唯一匹配所選 GGUF 組時透過 `POST /models` 下載；有歧義或未知 Tag 則使用原生 CLI 指定 Repository 相對路徑。

例如選擇 AD-Q4_K 及 None 時，送出 `{"model":"AtomicChat/Inkling-2-Mini-GGUF:AD-Q4_K","sidecars":[]}`。該 Repository 的 Q6_K 與 AD-IQ2_XXS 則有歧義，使用 Exact CLI。

Exact CLI 與 Sidecar Only 需要 PATH 中的 `llama.exe`，使用 `llama download -hf REPO -hff FILE --no-mmproj`。Sidecar 以完整檔名明確選擇，進度由原生 CLI 顯示，不使用 Router SSE。同一 Repository 有 Router 下載進行中時會拒絕 Exact CLI；根目錄有 `preset.ini` 時也會拒絕，以免 Runtime 優先處理 Preset。確認前可查看實際指令。

黃色 `*` 表示預測 Cache ID 衝突。Router 重掃 Cache 時可能縮短自訂 Tag，兩個檔案下載成功不代表 Router 一定有兩個獨立 Model ID。載入或移除前應核對檔案。主模型狀態保留精確 Router ID 回報的 Downloading／Incomplete；重命名、衝突或 Exact CLI 項目則可唯讀核對本機目前 HF Revision、完整相對路徑、Bytes、GGUF Header 及全部分割檔。不計算完整 SHA256。本機檢查僅適用本機 Router，依 LLAMA_CACHE、HF_HUB_CACHE、HUGGINGFACE_HUB_CACHE、HF_HOME、XDG_CACHE_HOME 順序及預設使用者 Cache 解析路徑。舊 Revision 或無法讀取的檔案可能仍顯示空白。一般 Sidecar 選單及 Sidecar Only 模式會唯讀核對個別候選檔案的本機 Snapshot；Downloaded 不代表 Router 一定選用該檔案。

## 獨立 Draft / Sidecar Only Repository

只有輔助 Artifact 的 Repository 可透過 HF Draft Metadata（Tag 或 Architecture）或已知檔名慣例（含 DFlash2）進入專用選單，不送出獨立主模型請求。選擇量化／檔案，確認原生指令後下載；本機核對成功顯示 `Artifact downloaded (local cache verified)`，無法核對時會提示。啟動 Router 連線檢查及原生 CLI 限制仍適用。自動分類不保證 Runtime 相容性。

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'z-lab/Qwen3.8-27B-DFlash2-GGUF'
```

加上 `-ListOnly -Details` 可唯讀查看狀態，不下載。下載 Draft 不代表推論時已啟用加速。

## Sidecar 選擇

| 類型 | 用途 |
|---|---|
| mmproj | 視覺／影像輸入 |
| mtp | Multi-token prediction 加速 |
| dflash | Speculative decoding 加速 |
| eagle3 | Speculative decoding 加速 |
| dspark | Speculative decoding 加速 |

以上為可辨識的檔名類型，不保證 Runtime 相容性。

| 模式 | 行為 |
|---|---|
| Auto | Router 預設，不傳送 sidecars 欄位 |
| None | 僅要求主模型，不刪除既有 Sidecars |
| Custom | 指定一種或多種 Sidecar 類型 |

使用上下方向鍵移動、Space 勾選、Enter 確認、Esc 取消。文字選單可輸入 D（Auto）、N（None）、逗號分隔的名稱或編號，以及 q 取消。畫面列出的檔案為候選項目，實際檔案由 Router 選擇。

## 下載與恢復

確認下載請求後開始監控。若模型已在下載中，程式直接監控既有任務，不重複提交。不同模型可使用不同終端機監控。

Router 下載的監控畫面顯示整體及個別檔案進度、速度與 ETA。Router 恢復連線後會自動重新連線。需要手動介入時，按 R 重試原始請求或 Q 結束監控；Ctrl+C 也只結束監控，不要求 Router 取消下載。程式不自行重啟 Router、刪除 Cache 或未經確認重送下載請求。

| 狀態 | 說明 |
|---|---|
| Downloaded（綠色） | Router 回報可用或本機主模型／Artifact／Sidecar Cache 核對成功 |
| Downloading（青色） | Router 回報正在下載 |
| Incomplete（黃色） | Router 回報尚未完整下載 |
| 空白 | 無法確認狀態 |

沒有可量測進度的檔案會在下載期間集中顯示。完成摘要依可取得的 SSE 檔名及 Router 回報的 Sidecar 類型顯示。完成狀態由 Router 確認，不進行獨立完整性驗證。

## 自訂啟動參數

| 參數 | 預設值 | 用途 |
|---|---|---|
| `-Repo` | 互動輸入 | Repository ID、網址或含量化版本的 ID |
| `-Router` | `http://127.0.0.1:9931` | Router 基礎網址 |
| `-PollSeconds` | 3 | 正常狀態查詢間隔（秒） |
| `-TimeoutMinutes` | 0 | 無時間上限；正整數設定監控上限（分鐘） |
| `-ListOnly` | 關閉 | 只列出模型，不下載 |
| `-Details` | 關閉 | 顯示全部檔名、預測 Cache ID 及狀態來源 |
| `-SidecarOnly` | 關閉 | 僅選擇精確 Sidecar 檔案 |
| `-Verbose` | 關閉 | 額外請求及診斷資訊 |

```powershell
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Repo 'ggml-org/Qwen3.8-27B-GGUF:Q4_K_M'
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1 -Router http://127.0.0.1:8080
```

## Hugging Face 認證（選用）

一般公開模型不需 Token。私人模型或 Gated Model 可前往 [Hugging Face](https://huggingface.co/settings/tokens) 建立具讀取權限的 Token，並先取得模型所需的存取授權。

在同一個 PowerShell 視窗設定 Token 後執行工具：

```powershell
$env:HF_TOKEN = 'hf_your_token'
powershell -ExecutionPolicy Bypass -File .\Llama-Model-Download-Manager.ps1
```

此 Token 僅用於 Hugging Face Repository 資訊查詢。實際下載由 Router 或原生 CLI 負責，可能需要另外設定認證。原生 CLI 繼承程序環境變數。在此設定 Token 不會更新已啟動的 Router 或 Llama App 環境變數。

使用完畢後移除：

```powershell
Remove-Item Env:HF_TOKEN
```

請勿分享真實 Token 或提交至 Git。**需要 HF Token 才能下載的模型（包含私人模型及 Gated Models）目前尚未驗證。**

## 技術說明與限制

程式透過 Hugging Face API 取得 Repository 資訊，並使用 Router 的 `GET /models`、`POST /models` 及 `GET /models/sse`。一般下載、儲存與推論由 Router 管理；Exact CLI 使用 -hff 交由原生下載器選檔。程式針對主模型、Draft 及 Sidecar 狀態唯讀核對指定本機 Snapshot 檔案，不修改 Cache。

速度與 ETA 依近期 SSE 事件估算。整體進度僅涵蓋具有可量測進度的檔案；已快取檔案可能不回報進度，未收到新事件也不代表下載停止。容量及速度使用十進位 GB 與 MB/s。

模型探索依賴 GGUF 檔名慣例，未知 Tag 仍列出但不自動交給 Router。選檔判斷依 b12826 原始碼，並非 Router 提供的 Dry Run API；其他 Build 可能不同。DFlash2 Exact CLI 下載與 Cache 重用已驗證；其他精確下載路徑及重啟後自訂 Tag 行為尚未完整端到端驗證。模型檔案大小不等於推論記憶體需求。HF Revision 為 Repository 資訊，本機檢查僅核對該 Snapshot，不涵蓋舊 Revision。下載 Sidecar 不代表推論時已啟用；Runtime Profile 管理尚未實作。

預設無限監控不改變 Router 下載行為。若遺失 SSE 完成事件，監控可能繼續等待；按 Q／Ctrl+C 離開並核對 Router 狀態。如需時間上限可指定正整數 `-TimeoutMinutes`。

## 疑難排解

| 狀況 | 建議處理方式 |
|---|---|
| Router 無法連線 | 啟動 Llama App 或相容 Router，確認位址 |
| Hugging Face 401/403 | 確認 Repository 權限及認證 |
| 未知量化版本 | 檢查完整檔名，適用時使用 Exact CLI |
| Cache ID 衝突 | 載入或移除前核對檔案；屬上游限制 |
| 速度或 ETA 顯示 `--` | 等待更多 SSE 事件 |
| SSE 中斷 | 等待自動重新連線 |
| HTTP 400 — already exists | 確認模型狀態，必要時重啟 Llama App 後 Retry |
| 下載中斷 | 恢復 Router 連線，於可用時 Retry |
| 監控逾時 | 重新執行程式監控既有下載 |

手動確認 Router 狀態：

```powershell
Invoke-RestMethod http://127.0.0.1:9931/models
```
