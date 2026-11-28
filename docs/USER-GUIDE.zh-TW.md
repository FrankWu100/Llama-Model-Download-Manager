# 使用指南 — v1.1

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

程式列出可辨識的量化版本、模型檔案大小、Router 狀態、HF Revision 與更新時間。若指定量化版本唯一符合則自動預選，否則手動選擇。若同一量化標籤對應多組檔案，程式會拒絕有歧義的選擇，而非自行猜測。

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

監控畫面顯示整體及個別檔案進度、速度與 ETA。Router 恢復連線後會自動重新連線。需要手動介入時，按 R 重試原始請求或 Q 結束監控；Ctrl+C 也只結束監控，不要求 Router 取消下載。程式不自行重啟 Router、刪除 Cache 或未經確認重送下載請求。

| 狀態 | 說明 |
|---|---|
| Downloaded | Router 資訊顯示已可用 |
| Downloading | Router 回報正在下載 |
| Incomplete | Router 回報尚未完整下載 |
| 空白 | 無法確認狀態 |

沒有可量測進度的檔案會在下載期間集中顯示。完成摘要依可取得的 SSE 檔名及 Router 回報的 Sidecar 類型顯示。完成狀態由 Router 確認，不進行獨立完整性驗證。

## 自訂啟動參數

| 參數 | 預設值 | 用途 |
|---|---|---|
| `-Repo` | 互動輸入 | Repository ID、網址或含量化版本的 ID |
| `-Router` | `http://127.0.0.1:9931` | Router 基礎網址 |
| `-PollSeconds` | 3 | 正常狀態查詢間隔（秒） |
| `-TimeoutMinutes` | 180 | 監控逾時（分鐘） |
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

此 Token 僅用於 Hugging Face Repository 資訊查詢。實際下載由 Router 負責，可能需要另外設定認證。在此設定 Token 不會更新已啟動的 Router 或 Llama App 環境變數。

使用完畢後移除：

```powershell
Remove-Item Env:HF_TOKEN
```

請勿分享真實 Token 或提交至 Git。**需要 HF Token 才能下載的模型（包含私人模型及 Gated Models）目前尚未驗證。**

## 技術說明與限制

程式透過 Hugging Face API 取得 Repository 資訊，並使用 Router 的 `GET /models`、`POST /models` 及 `GET /models/sse`。檔案選擇、下載、儲存與推論由 Router 管理，程式不直接掃描或修改 Cache。

速度與 ETA 依近期 SSE 事件估算。整體進度僅涵蓋具有可量測進度的檔案；已快取檔案可能不回報進度，未收到新事件也不代表下載停止。容量及速度使用十進位 GB 與 MB/s。

模型探索依賴可辨識的 GGUF 檔名。模型檔案大小不等於推論記憶體需求。HF Revision 為 Repository 資訊，不代表已驗證本機版本。下載 Sidecar 不代表推論時已啟用；Runtime Profile 管理尚未實作。

## 疑難排解

| 狀況 | 建議處理方式 |
|---|---|
| Router 無法連線 | 啟動 Llama App 或相容 Router，確認位址 |
| Hugging Face 401/403 | 確認 Repository 權限及認證 |
| 無可辨識量化版本 | 檢查 Repository 檔名及模型說明 |
| 速度或 ETA 顯示 `--` | 等待更多 SSE 事件 |
| SSE 中斷 | 等待自動重新連線 |
| HTTP 400 — already exists | 確認模型狀態，必要時重啟 Llama App 後 Retry |
| 下載中斷 | 恢復 Router 連線，於可用時 Retry |
| 監控逾時 | 重新執行程式監控既有下載 |

手動確認 Router 狀態：

```powershell
Invoke-RestMethod http://127.0.0.1:9931/models
```
