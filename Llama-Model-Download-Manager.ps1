# Llama Model Download Manager
# Version: 1.1
# Author: Frank Wu
# Copyright (c) 2026 Frank Wu
# Licensed under the GNU General Public License v3.0
# SPDX-License-Identifier: GPL-3.0-only
#
[CmdletBinding()]
param([string]$Repo, [string]$Router = 'http://127.0.0.1:9931', [int]$PollSeconds = 3, [int]$TimeoutMinutes = 180)
$ErrorActionPreference = 'Stop'
$client = $null; $reader = $null; $streamResponse = $null; $cancel = $null
function Show-Section($name) {
    Write-Host ""
    Write-Host "  $name" -ForegroundColor Cyan
    Write-Host ('─' * 64) -ForegroundColor DarkGray
}
function Format-Size($n) { if ($null -eq $n) { return 'Unknown' }; return ('{0:N2} GB' -f ($n / 1e9)) }
# Four byte observations define up to three effective event intervals.
function Get-EventRate($samples) {
    if ($samples.Count -lt 2) { return $null }
    $first = $samples[0]; $last = $samples[$samples.Count-1]
    $dt = ($last.Time - $first.Time).TotalSeconds
    if ($dt -le 0) { return $null }
    return ([double]$last.Done - [double]$first.Done)/$dt
}
function Get-EventInterval($samples) {
    if ($samples.Count -lt 2) { return $null }
    return ($samples[$samples.Count-1].Time - $samples[0].Time).TotalSeconds / ($samples.Count-1)
}
function Format-ETA([double]$seconds) {
    $t = [TimeSpan]::FromSeconds([Math]::Min(31536000.0,$seconds))
    return ('{0:00}h {1:00}m {2:00}s' -f [Math]::Floor($t.TotalHours),$t.Minutes,$t.Seconds)
}
function Select-Index($prompt, $count, $defaultIndex = -1) {
    do { $s = (Read-Host $prompt).Trim(); if (-not $s -and $defaultIndex -ge 0 -and $defaultIndex -lt $count) { return $defaultIndex }; $n = 0; if ([int]::TryParse($s,[ref]$n) -and $n -ge 1 -and $n -le $count) { return ($n-1) }; if ($s -eq 'q') { throw 'Cancelled' } } while ($true)
}
function Select-SidecarsText($types, $descriptions) {
    Write-Host '  [D] Auto - Router defaults (recommended)' -ForegroundColor Green
    Write-Host '  [N] None - Main model only'
    for ($i=0; $i -lt $types.Count; $i++) {
        Write-Host ('  [{0}] {1} - {2}' -f ($i+1),$types[$i],$descriptions[$types[$i]])
    }
    while ($true) {
        $pick = (Read-Host 'Sidecars [D] (D/N, names or numbers e.g. 1,2; q to cancel)').Trim()
        if ($pick -in @('','D','Auto')) { return @{Mode='Auto'; Types=@()} }
        if ($pick -in @('N','None')) { return @{Mode='None'; Types=@()} }
        if ($pick -eq 'q') { return @{Mode='Cancel'; Types=@()} }
        $selected = @(); $valid = $true
        foreach ($part in ($pick -split ',')) {
            $part = $part.Trim(); $n = 0
            if ([int]::TryParse($part,[ref]$n) -and $n -ge 1 -and $n -le $types.Count) { $selected += $types[$n-1] }
            elseif ($types -contains $part) { $selected += @($types | Where-Object { $_ -eq $part }) }
            else { $valid = $false; break }
        }
        if ($valid -and $selected.Count) { return @{Mode='Custom'; Types=@($selected | Sort-Object -Unique)} }
        Write-Host 'Invalid selection.' -ForegroundColor Yellow
    }
}
function Select-Sidecars($types, $descriptions) {
    $mode = 'Auto'; $selected = @(); $cursor = 0
    $labels = @('Auto - Router defaults (recommended)', 'None - Main model only')
    foreach ($t in $types) { $labels += "$t - $($descriptions[$t])" }
    try {
        if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or $Host.Name -ne 'ConsoleHost') { throw 'Non-interactive console' }
        $width = [Console]::BufferWidth
        if ($width -lt 65 -or [Console]::WindowHeight -lt ($labels.Count + 3)) { throw 'Console too small' }
        # Reserve lines before drawing so scrolling cannot move the menu anchor.
        for ($i=0; $i -lt ($labels.Count + 1); $i++) { [Console]::WriteLine() }
        $top = [Console]::CursorTop - $labels.Count - 1
        if ($top -lt 0) { throw 'Console cursor unavailable' }
        while ($true) {
            if ([Console]::BufferWidth -ne $width) { throw 'Console resized' }
            [Console]::SetCursorPosition(0,$top)
            for ($i=0; $i -lt $labels.Count; $i++) {
                $active = if ($i -eq 0) { $mode -eq 'Auto' } elseif ($i -eq 1) { $mode -eq 'None' } else { $selected -contains $types[$i-2] }
                $mark = if ($active) {'x'} else {' '}
                $pointer = if ($i -eq $cursor) {'>'} else {' '}
                $color = if ($i -eq $cursor) {'Cyan'} elseif ($active) {'Green'} else {'Gray'}
                $line = '  {0} [{1}] {2}' -f $pointer,$mark,$labels[$i]
                Write-Host $line.PadRight($width-1) -ForegroundColor $color
            }
            Write-Host ('  Up/Down Move | Space Toggle | Enter Confirm | Esc Cancel').PadRight($width-1) -ForegroundColor DarkGray
            $key = [Console]::ReadKey($true).Key
            switch ($key) {
                'UpArrow' { $cursor = ($cursor + $labels.Count - 1) % $labels.Count }
                'DownArrow' { $cursor = ($cursor + 1) % $labels.Count }
                'Spacebar' {
                    if ($cursor -lt 2) { $mode = @('Auto','None')[$cursor]; $selected = @() }
                    else {
                        $t = $types[$cursor-2]
                        if ($selected -contains $t) { $selected = @($selected | Where-Object { $_ -ne $t }) }
                        else { $selected += $t }
                        $mode = if ($selected.Count) {'Custom'} else {'None'}
                    }
                }
                'Enter' { return @{Mode=$mode; Types=@($selected)} }
                'Escape' { return @{Mode='Cancel'; Types=@()} }
            }
        }
    } catch {
        Write-Host '  Interactive menu unavailable; using text selection.' -ForegroundColor Yellow
        return (Select-SidecarsText $types $descriptions)
    }
}
function Get-DisplayStatus($entry) {
    if (-not $entry) { return '' }
    switch ($entry.status.value) {
        'downloading' { return 'Downloading' }
        'incomplete' { return 'Incomplete' }
        'downloaded' { return 'Downloaded' }
        'loaded' { return 'Downloaded' }
        'sleeping' { return 'Downloaded' }
        'unloaded' { if ($entry.source -eq 'cache' -and $entry.can_remove -eq $true) { return 'Downloaded' } }
    }
    return ''
}
function Get-StatusColor($status) {
    switch ($status) { 'Downloaded' {'Green'} 'Downloading' {'Cyan'} 'Incomplete' {'Yellow'} default {'Gray'} }
}
function Get-ApiError($record) {
    $code = ''; if ($record.Exception.Response) { try { $code = 'HTTP ' + [int]$record.Exception.Response.StatusCode } catch {} }
    $detail = $record.ErrorDetails.Message
    if (-not $detail) { $detail = $record.Exception.Message }
    return "$code $detail".Trim()
}
function Get-ModelEntry($id) {
    $result = Invoke-RestMethod "$Router/models" -TimeoutSec 5
    if (-not $result.PSObject.Properties['data']) { throw 'Unexpected /models response.' }
    @($result.data | Where-Object id -eq $id) | Select-Object -First 1
}
try {
    Show-Section 'LLAMA / Model Download Manager v1.1'
    Write-Host "  Checking Router | $Router" -ForegroundColor DarkGray
    try {
        $routerResponse = Invoke-RestMethod "$Router/models" -TimeoutSec 5
        if ($null -eq $routerResponse -or -not $routerResponse.PSObject.Properties['data']) {
            throw 'Unexpected /models response.'
        }
        $local = @($routerResponse.data)
    } catch {
        throw "Router unavailable | $Router/models`nStart Llama App or a compatible llama.cpp Router, then retry.`nDetails: $($_.Exception.Message)"
    }
    Write-Host "  Router connected | $Router" -ForegroundColor Green
    if (-not $Repo) { $Repo = Read-Host 'Hugging Face repo ID[:quant] or URL' }
    $Repo = $Repo.Trim() -replace '^https?://huggingface\.co/',''
    $Repo = $Repo -replace '/(?:tree|blob|resolve)/.*$','' -replace '[?#].*$',''
    $requestedQuant = $null
    if ($Repo -match '^([\w.-]+/[\w.-]+):([^/:]+)$') {
        $Repo = $Matches[1]
        $requestedQuant = $Matches[2].Trim()
    }
    $Repo = $Repo.TrimEnd('/')
    if ($Repo -notmatch '^[\w.-]+/[\w.-]+$') { throw 'Expected owner/repository' }
    $headers = @{}; if ($env:HF_TOKEN) { $headers.Authorization = "Bearer $env:HF_TOKEN" }
    try {
        $hf = Invoke-RestMethod "https://huggingface.co/api/models/${Repo}?blobs=true" -Headers $headers -TimeoutSec 30
    } catch {
        throw "Hugging Face metadata request failed | $Repo`nCheck internet access, repository ID and access permissions.`nDetails: $($_.Exception.Message)"
    }
    $files = @($hf.siblings | Where-Object { $_.rfilename -match '\.gguf$' })
    $sidePattern = '(?i)(?:^|[/_.-])(mmproj|mtp|dflash|eagle3|dspark)(?=[/_.-]|$)'
    $sideFiles = @($files | Where-Object { $_.rfilename -match $sidePattern })
    $main = @($files | Where-Object { $_.rfilename -notmatch $sidePattern -and $_.rfilename -notmatch '(?i)(imatrix|importance_matrix)' })
    $quantPattern = '(?i)(?:^|[-_])((?:UD-)?(?:IQ[1-4]_[A-Z0-9_]+|Q[2-8]_[A-Z0-9_]+|NVFP4|MXFP4|MXFP8|FP8|BF16|F16|F32|TQ[12]_0))$'
    $rows = @()
    foreach ($f in $main) {
        $stem = [IO.Path]::GetFileNameWithoutExtension($f.rfilename) -replace '-\d{5}-of-\d{5}$',''
        $quant = if ($stem -match $quantPattern) { $Matches[1].ToUpperInvariant() } else { $null }
        if (-not $quant) { Write-Host "Unrecognized main file (not auto-selectable): $($f.rfilename)" -ForegroundColor Yellow; continue }
        $rows += [pscustomobject]@{ Quant=$quant; File=$f.rfilename; Size=$f.size; Stem=$stem; Folder=([IO.Path]::GetDirectoryName($f.rfilename)) }
    }
    $choices = @($rows | Group-Object Quant | ForEach-Object {
        $g = @($_.Group); $variants = @($g | Group-Object -Property Folder,Stem)
        $id = "${Repo}:$($_.Name)"; $existing = @($local | Where-Object id -eq $id)
        $size = if ($variants.Count -eq 1 -and @($g | Where-Object {$null -eq $_.Size}).Count -eq 0) { ($g | Measure-Object Size -Sum).Sum } else { $null }
        [pscustomobject]@{ Quant=$_.Name; Id=$id; Size=$size; Variants=$variants.Count; Files=$g; Status=if($existing.Count){Get-DisplayStatus $existing[0]}else{''} }
    } | Sort-Object Quant)
    if (-not $choices.Count) { throw 'No recognized quantization tags. Inspect the repository files manually.' }
    $defaultIndex = -1
    if ($requestedQuant) {
        for ($i=0; $i -lt $choices.Count; $i++) {
            if ($choices[$i].Quant -eq $requestedQuant -and $choices[$i].Variants -eq 1) { $defaultIndex = $i; break }
        }
    }
    Show-Section '01 | MODEL SELECTION'
    Write-Host "  Repository  : $Repo"
    if ($hf.sha) { Write-Host "  HF Revision : $($hf.sha.Substring(0,[Math]::Min(8,$hf.sha.Length)))" }
    if ($hf.lastModified) { Write-Host ('  HF Updated  : {0:yyyy-MM-dd HH:mm} UTC' -f ([DateTimeOffset]::Parse([string]$hf.lastModified).UtcDateTime)) }
    if ($defaultIndex -ge 0) {
        Write-Host "  Requested quantization: $($choices[$defaultIndex].Quant) [Default]" -ForegroundColor Cyan
    } elseif ($requestedQuant) {
        Write-Host "  Requested quantization '$requestedQuant' not found or ambiguous. Select manually." -ForegroundColor Yellow
    }
    Write-Host ('  {0,-4} {1,-20} {2,-14} {3}' -f 'ID','QUANT','SIZE','ROUTER STATUS') -ForegroundColor DarkGray
    Write-Host '  Disk size only; runtime compatibility not verified.' -ForegroundColor DarkGray
    for($i=0;$i -lt $choices.Count;$i++) {
        $c=$choices[$i]; $label=$c.Status
        if ($i -eq $defaultIndex) { $label += ' [Default]' }
        Write-Host ('  {0,-4} {1,-20} {2,-14} ' -f ($i+1),$c.Quant,(Format-Size $c.Size)) -NoNewline
        Write-Host $label -ForegroundColor (Get-StatusColor $c.Status)
    }
    $prompt = if ($defaultIndex -ge 0) { 'Select quantization [{0}] (Enter for default, q to cancel)' -f ($defaultIndex+1) } else { 'Select quantization (q to cancel)' }
    $chosen = $choices[(Select-Index $prompt $choices.Count $defaultIndex)]
    if ($chosen.Variants -gt 1) { throw 'Multiple file variants share this tag. Router selection is ambiguous; use the repository instructions instead.' }
    Show-Section "02 | SIDECARS - $($chosen.Quant)"
    $descriptions = @{
        mmproj = 'Vision / image input'
        mtp = 'Multi-token prediction acceleration'
        dflash = 'Speculative decoding acceleration'
        eagle3 = 'Speculative decoding acceleration'
        dspark = 'Speculative decoding acceleration'
    }
    $types = @()
    foreach($f in $sideFiles){ if($f.rfilename -match $sidePattern){ $types += $Matches[1].ToLowerInvariant() } }
    $types = @($types | Sort-Object -Unique)
    $sideEntry = @($local | Where-Object id -eq $chosen.Id) | Select-Object -First 1
    Write-Host '  Select types; files below are alternatives.' -ForegroundColor DarkGray
    foreach($t in $types){
        $hint = if($t -eq 'mmproj'){'VISION'}else{'ACCELERATION'}
        $sideStatus = ''
        if ($sideEntry.incomplete_sidecars -contains $t) { $sideStatus = 'Incomplete' }
        elseif ($sideEntry.sidecars -contains $t) {
            if ($sideEntry.status.value -eq 'downloading') { $sideStatus = '' }
            elseif ((Get-DisplayStatus $sideEntry) -eq 'Downloaded') { $sideStatus = 'Downloaded' }
        }
        Write-Host ("  {0}: {1} [{2}]" -f $t,$descriptions[$t],$hint) -ForegroundColor Cyan -NoNewline
        Write-Host "  $sideStatus" -ForegroundColor (Get-StatusColor $sideStatus)
        $variants = @($sideFiles | Where-Object { $_.rfilename -match $sidePattern -and $Matches[1] -eq $t })
        foreach($f in $variants){ Write-Host ('    {0} ({1})' -f $f.rfilename,(Format-Size $f.size)) -ForegroundColor Gray }
        Write-Host '    Exact file: resolved by Router; see live download below.' -ForegroundColor DarkGray
    }
    if(-not $types.Count){ Write-Host 'No matching sidecar filenames found.' }
    $body = @{model=$chosen.Id}
    $selection = Select-Sidecars $types $descriptions
    if ($selection.Mode -eq 'Cancel') { return }
    if ($selection.Mode -ne 'Auto') { $body.sidecars = @($selection.Types) }
    if(-not $body.ContainsKey('sidecars')){ Write-Host 'Selected: Router defaults (types and files resolved by Router)' -ForegroundColor Green }
    elseif($body.sidecars.Count -eq 0){ Write-Host 'Selected: no sidecars' -ForegroundColor Yellow }
    else { Write-Host ('Selected: ' + ($body.sidecars -join ', ')) -ForegroundColor Cyan }
    Show-Section "03 | DOWNLOAD REVIEW"
    Write-Host "Main model: $($chosen.Id) | $(Format-Size $chosen.Size)"
    Write-Host 'Files and storage are managed exclusively by the Router.'
    $json = $body | ConvertTo-Json -Depth 5
    Write-Host "Request: $Router/models" -ForegroundColor DarkGray
    Write-Verbose $json
    $before = Get-ModelEntry $chosen.Id
    $prompt = if ($before.status.value -eq 'downloading') { 'Monitor existing download? [y/N]' } else { 'Submit download request? [y/N]' }
    if ((Read-Host $prompt) -notmatch '^(y|yes)$') { return }
    Add-Type -AssemblyName System.Net.Http
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [System.Threading.Timeout]::InfiniteTimeSpan
    Show-Section '04 | DOWNLOAD MONITOR'
    Write-Host 'Monitoring Router. Ctrl+C stops monitoring, not the Router download.' -ForegroundColor Cyan
    $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
    $unmeasured = @{}; $seen = @{}; $history = @{}; $lastAdvance = @{}; $entry = $null
    $nextPoll = Get-Date; $nextDraw = Get-Date; $readTask = $null
    $state = 'waiting'; $eventState = ''; $sseFailed = $true
    $lastLines = 0; $lastSignature = ''; $lastPollError = ''
    $requestTask = $null; $nextConnect = Get-Date; $connectStarted = Get-Date
    $pendingSubmit = $true; $retry = $false; $online = $true; $acceptedAt = $null
    $requestError = ''; $finished = $false; $quit = $false; $stopped = $false
    while ((Get-Date) -lt $deadline) {
        $now = Get-Date
        if ($sseFailed -and $now -ge $nextConnect -and -not $requestTask -and $online) {
            if ($cancel) { $cancel.Cancel() }
            if ($reader) { $reader.Dispose(); $reader = $null }
            if ($streamResponse) { $streamResponse.Dispose(); $streamResponse = $null }
            if ($cancel) { $cancel.Dispose() }
            $cancel = New-Object System.Threading.CancellationTokenSource
            $requestTask = $client.GetAsync("$Router/models/sse", [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $cancel.Token)
            $connectStarted = $now
        }
        if ($requestTask -and ($requestTask.IsCompleted -or ($now-$connectStarted).TotalSeconds -ge 5)) {
            try {
                if (-not $requestTask.IsCompleted) { $cancel.Cancel(); throw 'SSE connection timeout' }
                $streamResponse = $requestTask.GetAwaiter().GetResult()
                $null = $streamResponse.EnsureSuccessStatusCode()
                $reader = New-Object System.IO.StreamReader($streamResponse.Content.ReadAsStreamAsync().GetAwaiter().GetResult())
                $readTask = $reader.ReadLineAsync()
                $sseFailed = $false; $history = @{}; $lastAdvance = @{}
                foreach ($url in $seen.Keys) { $history[$url] = New-Object System.Collections.ArrayList; $lastAdvance[$url] = $now }
            } catch { $sseFailed = $true; $nextConnect = $now.AddSeconds(5) }
            $requestTask = $null
        }
        if ($pendingSubmit -and (-not $sseFailed -or ($now-$connectStarted).TotalSeconds -ge 5 -or $nextConnect -gt $now)) {
            $pendingSubmit = $false; $requestError = ''; $retry = $false; $eventState = ''; $stopped = $false
            try {
                $entry = Get-ModelEntry $chosen.Id
                if ($entry.status.value -eq 'downloading') { $state = 'downloading' }
                else {
                    $response = Invoke-RestMethod "$Router/models" -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 30
                    if ($response.success -eq $false) { throw ($response | ConvertTo-Json -Depth 10 -Compress) }
                    $state = 'waiting'
                }
                $acceptedAt = Get-Date; $nextPoll = Get-Date
            } catch { $requestError = Get-ApiError $_; $retry = $true; $nextPoll = Get-Date }
        }
        # Consume a bounded batch so continuous events cannot starve status polling.
        for ($j=0; $j -lt 100 -and $readTask -and $readTask.IsCompleted; $j++) {
            try { $line = $readTask.GetAwaiter().GetResult() } catch { $line = $null }
            if ($null -eq $line) { $readTask = $null; $sseFailed = $true; $nextConnect = $now.AddSeconds(1); break }
            $readTask = $reader.ReadLineAsync()
            if (-not $line.StartsWith('data:')) { continue }
            try { $evt = $line.Substring(5).Trim() | ConvertFrom-Json } catch { continue }
            if ($evt.model -ne $chosen.Id) { continue }
            if ($evt.event -in @('download_finished','download_failed')) { $eventState = $evt.event; $stopped = $evt.data.stopped -eq $true; $nextPoll = Get-Date }
            if ($evt.event -ne 'download_progress' -or -not $evt.data.progress) { continue }
            foreach ($prop in $evt.data.progress.PSObject.Properties) {
                $v = $prop.Value
                $url = $prop.Name
                $name = [Uri]::UnescapeDataString(($url -split '\?')[0].Split('/')[-1])
                if ($null -eq $v.done -or $null -eq $v.total -or $v.total -le 0) {
                    if (-not $seen.ContainsKey($url)) { $unmeasured[$url] = $name }; continue
                }
                $unmeasured.Remove($url)
                $lastEvent = Get-Date
                if (-not $seen.ContainsKey($url) -or $v.done -lt $seen[$url].Done -or $v.total -ne $seen[$url].Total) {
                    $history[$url] = New-Object System.Collections.ArrayList
                }
                $samples = $history[$url]
                if ($samples.Count -eq 0 -or $v.done -gt $samples[$samples.Count-1].Done) {
                    $lastAdvance[$url] = $lastEvent
                    $null = $samples.Add(@{Done=[double]$v.done;Time=$lastEvent})
                    while ($samples.Count -gt 4) { $samples.RemoveAt(0) }
                }
                $seen[$url] = @{Name=$name;Done=[double]$v.done;Total=[double]$v.total}
            }
        }
        if ($now -ge $nextPoll) {
            try {
                $entry = Get-ModelEntry $chosen.Id; $online = $true; $lastPollError = ''
                $state = if ($entry) { [string]$entry.status.value } else { 'not listed' }
                if ($state -eq 'downloading') { $retry = $false; $requestError = '' }
                elseif ($acceptedAt -and ($now-$acceptedAt).TotalSeconds -ge 8 -and -not $pendingSubmit -and $eventState -ne 'download_finished') { $retry = $true }
            } catch { $online = $false; $lastPollError = 'Router unavailable'; $sseFailed = $true; $readTask = $null }
            $nextPoll = $now.AddSeconds($(if ($online) { [Math]::Max(1,$PollSeconds) } else { 5 }))
        }
        if ($eventState -eq 'download_failed' -and $state -ne 'downloading') { $retry = $true }
        $terminal = $eventState -eq 'download_finished'
        if ($terminal) {
            $requestError = ''; $retry = $false
            $refreshUntil = (Get-Date).AddSeconds(5)
            do {
                try { $entry = Get-ModelEntry $chosen.Id } catch { break }
                if ($entry -and $entry.status.value -ne 'downloading') { break }
                Start-Sleep -Milliseconds 300
            } while ((Get-Date) -lt $refreshUntil)
        }
        if (-not $pendingSubmit -and -not $terminal) {
            try {
                if ([Console]::KeyAvailable) {
                    $key = [Console]::ReadKey($true).Key
                    if ($key -eq 'Q') { $quit = $true; break }
                    if ($key -eq 'R' -and $retry -and $online) {
                        $pendingSubmit = $true; $retry = $false; $requestError = ''; $eventState = ''; $acceptedAt = $null
                        $unmeasured = @{}; $seen = @{}; $history = @{}; $lastAdvance = @{}; $state = 'waiting'
                    }
                }
            } catch {}
        }
        $now = Get-Date
        if ($now -ge $nextDraw -or $terminal) {
            $lines = @("  Status: $state $eventState $lastPollError")
            $colors = @('Cyan')
            if ($terminal) { $lines[0] = '  Status: Completed (Router confirmed)'; $colors[0] = 'Green' }
            elseif (-not $online) { $lines[0] = '  Status: Router unavailable'; $colors[0] = 'Yellow' }
            elseif ($requestError) { $lines[0] = '  Status: Request rejected or unconfirmed'; $colors[0] = 'Red' }
            elseif ($eventState -eq 'download_failed') { $lines[0] = if ($stopped) {'  Status: Download stopped'} else {'  Status: Download failed'}; $colors[0] = 'Yellow' }
            elseif ($retry) { $lines[0] = '  Status: Completion unverified'; $colors[0] = 'Yellow' }
            $sumDone = 0.0; $sumTotal = 0.0; $sumRate = 0.0; $complete = 0
            $rates = @{}; $intervals = @{}; $idle = @{}; $waiting = @{}; $stale = @{}
            $active = 0; $known = 0
            foreach ($url in $seen.Keys) {
                $v = $seen[$url]; $sumDone += $v.Done; $sumTotal += $v.Total
                if ($v.Done -ge $v.Total) { $complete++; continue }
                $active++
                $samples = $history[$url]
                $idle[$url] = [Math]::Max(0.0,($now-$lastAdvance[$url]).TotalSeconds)
                $interval = Get-EventInterval $samples
                if ($null -ne $interval -and $interval -gt 0) {
                    $intervals[$url] = $interval
                    $waiting[$url] = $idle[$url] -gt [Math]::Max(5.0,2.0*$interval)
                    $stale[$url] = $idle[$url] -gt [Math]::Max(10.0,4.0*$interval)
                } else { $waiting[$url] = $false; $stale[$url] = $false }
                $r = Get-EventRate $samples
                if ($null -ne $r -and $r -gt 0 -and -not $stale[$url] -and -not $sseFailed -and $online -and -not $retry) {
                    $rates[$url] = $r; $sumRate += $r; $known++
                }
            }
            if ($state -eq 'downloading' -and -not $terminal -and $online -and -not $retry) {
                if ($sseFailed) { $lines[0] = '  Status: SSE disconnected'; $colors[0] = 'Yellow' }
                elseif ($stale.Values -contains $true) { $lines[0] = '  Status: No recent progress reported'; $colors[0] = 'Yellow' }
                elseif ($waiting.Values -contains $true) { $lines[0] = '  Status: Waiting for progress'; $colors[0] = 'Yellow' }
            }
            if ($sumTotal -gt 0) {
                $overall = [Math]::Min(100.0,100.0*$sumDone/$sumTotal)
                $rateKnown = $active -gt 0 -and $known -eq $active
                $speed = if($rateKnown){'{0:N2} MB/s' -f ($sumRate/1e6)}else{'--'}
                $eta = if($sumDone -ge $sumTotal){'00h 00m 00s'}elseif($rateKnown -and $sumRate -gt 0){Format-ETA (($sumTotal-$sumDone)/$sumRate)}else{'--'}
                $lines += ('  {0,-18} {1,-18} {2}' -f 'PROGRESS*','SPEED','ETA*'); $colors += 'DarkGray'
                $lines += ('  {0,-18} {1,-18} {2}' -f ('{0:N2}%' -f $overall),$speed,$eta); $colors += 'Cyan'
                $lines += ('  ' + ('─' * 60)); $colors += 'DarkGray'
            }
            if ($seen.Count) {
                foreach ($url in @($seen.Keys | Sort-Object)) {
                    $v = $seen[$url]; $pct = [Math]::Max(0.0,[Math]::Min(100.0,100.0*[double]$v.Done/[double]$v.Total))
                    $fill = [int][Math]::Floor($pct/2.5); $rate = ' | -- MB/s'
                    if ($rates.ContainsKey($url)) { $rate = ' | {0:N2} MB/s' -f ($rates[$url]/1e6) }
                    if ($stale[$url]) { $rate += ' | No recent progress' } elseif ($waiting[$url]) { $rate += ' | Waiting' }
                    $lines += ('  ' + $v.Name); $colors += 'Gray'
                    $lines += ('  {0}  {1,7:N2}%' -f (('█'*$fill)+('░'*(40-$fill))),$pct)
                    $colors += $(if($v.Done -ge $v.Total){'Green'}else{'Cyan'})
                    $lines += ('  {0} / {1}{2}' -f (Format-Size $v.Done),(Format-Size $v.Total),$(if($v.Done -ge $v.Total){' | Complete'}else{$rate})); $colors += 'Gray'
                    $lines += ''; $colors += 'Gray'
                }
                if ($active -gt 0) {
                    $age = ($idle.Values | Measure-Object -Maximum).Maximum
                    $avg = if ($intervals.Count) { '{0:N2}s' -f (($intervals.Values | Measure-Object -Average).Average) } else { '--' }
                    $lines += ('  Last advance (oldest active): {0:N1}s | Avg interval: {1}' -f $age,$avg); $colors += 'DarkGray'
                }
                $lines += ('  Files: {0}/{1} complete | *Measured files only' -f $complete,$seen.Count); $colors += 'DarkGray'
            } else { $lines += $(if ($terminal) { '  No additional download progress reported.' } else { '  Waiting for file events (cached files may not emit progress).' }); $colors += 'DarkGray' }
            if ($unmeasured.Count -and -not $terminal) {
                $lines += ''; $colors += 'Gray'
                $lines += '  Additional files (possibly cached):'; $colors += 'DarkGray'
                foreach ($url in @($unmeasured.Keys | Sort-Object)) {
                    $lines += ('    ' + $unmeasured[$url]); $colors += 'DarkGray'
                }
            }
            if ($terminal) {
                $mainStatus = Get-DisplayStatus $entry
                $observedNames = @(@($seen.Values | ForEach-Object { $_.Name }) + @($unmeasured.Values) | Where-Object { $_ } | Sort-Object -Unique)
                $measuredNames = @($seen.Values | ForEach-Object { $_.Name })
                $mainNames = @($unmeasured.Values | Where-Object { $_ -notmatch $sidePattern } | Sort-Object -Unique)
                if (-not $mainNames.Count -and -not @($measuredNames | Where-Object { $_ -notmatch $sidePattern }).Count) {
                    $mainNames = @($chosen.Id)
                }
                if ($mainNames.Count) {
                    $lines += ''; $colors += 'Gray'
                    $lines += '  Main model'; $colors += 'Gray'
                    foreach ($name in $mainNames) {
                        $lines += ('    {0}  {1}' -f $name,$mainStatus).TrimEnd(); $colors += (Get-StatusColor $mainStatus)
                    }
                }
                $observedTypes = @(foreach ($name in $observedNames) { if ($name -match $sidePattern) { $Matches[1].ToLowerInvariant() } })
                $finalTypes = @(@($entry.sidecars) + @($entry.incomplete_sidecars) + $observedTypes | Where-Object { $_ } | Sort-Object -Unique)
                if ($finalTypes.Count) {
                    $lines += ''; $colors += 'Gray'
                    $lines += '  Sidecars'; $colors += 'Gray'
                    foreach ($t in $finalTypes) {
                        $sideStatus = ''
                        if ($entry.incomplete_sidecars -contains $t) { $sideStatus = 'Incomplete' }
                        elseif (($entry.sidecars -contains $t) -and ($mainStatus -eq 'Downloaded')) { $sideStatus = 'Downloaded' }
                        $names = @(foreach ($name in $observedNames) { if ($name -match $sidePattern -and $Matches[1] -eq $t) { $name } })
                        if (-not $names.Count) { $names = @($t) }
                        foreach ($name in $names) {
                            $lines += ('    {0}  {1}' -f $name,$sideStatus).TrimEnd(); $colors += (Get-StatusColor $sideStatus)
                        }
                    }
                }
            }
            if ($sseFailed -and -not $terminal) { $lines += '  SSE disconnected; last known progress.'; $colors += 'Yellow' }
            if ($requestError) { $lines += "  POST $Router/models"; $colors += 'Gray'; foreach ($part in ($requestError -split "`r?`n")) { $lines += "  $part"; $colors += 'Yellow' } }
            if ($requestError -match 'already exists') { $lines += '  Router rejected an existing model. Restart Llama App if needed, then retry.'; $colors += 'Yellow' }
            if (-not $terminal) {
                if (-not $online) { $lines += '  Waiting for Router. Restart Llama App if needed. [Q] Quit'; $colors += 'Yellow' }
                elseif ($retry) { $lines += '  [R] Retry download | [Q] Quit'; $colors += 'Cyan' }
            }
            $signature = $lines -join '|'
            if ($signature -ne $lastSignature) {
                # Update in place when the terminal supports cursor movement; otherwise append.
                try {
                    $width = [Math]::Min([Console]::BufferWidth,[Console]::WindowWidth)
                    if ($lastLines -gt 0 -and [Console]::CursorTop -ge $lastLines) { [Console]::SetCursorPosition(0,[Console]::CursorTop-$lastLines) }
                    $wrapped = @(); $wrappedColors = @()
                    for ($k=0; $k -lt $lines.Count; $k++) {
                        $text = [string]$lines[$k]; $limit = [Math]::Max(1,$width-1)
                        do {
                            $take = [Math]::Min($limit,$text.Length)
                            $wrapped += $text.Substring(0,$take); $wrappedColors += $colors[$k]
                            $text = $text.Substring($take)
                        } while ($text.Length -gt 0)
                    }
                    $lines = $wrapped; $colors = $wrappedColors
                    $count = [Math]::Max($lastLines,$lines.Count)
                    for ($k=0;$k -lt $count;$k++) {
                        $text = if ($k -lt $lines.Count) { $lines[$k] } else { '' }
                         $color = if ($k -lt $colors.Count) { $colors[$k] } else { 'Gray' }
                        Write-Host ($text.PadRight($width-1)) -ForegroundColor $color
                    }
                    $lastLines = $count
                } catch { $lines | ForEach-Object { Write-Host $_ }; $lastLines = 0 }
                $lastSignature = $signature
            }
            $nextDraw = $now.AddSeconds(1)
        }
        if ($terminal) { $finished = $true; break }
        Start-Sleep -Milliseconds 100
    }
    if (-not $finished -and -not $quit) { Write-Warning 'Monitoring timeout; download may still be running.' }
    if ($entry) { $entry | ConvertTo-Json -Depth 15 | Write-Verbose }
    if ($eventState) { Write-Verbose "Final SSE event: $eventState" }
} catch { Write-Host $_.Exception.Message -ForegroundColor Red } finally {
    if ($cancel) { $cancel.Cancel() }
    if ($client) { $client.Dispose() }
    if ($reader) { $reader.Dispose() }
    if ($streamResponse) { $streamResponse.Dispose() }
    if ($cancel) { $cancel.Dispose() }
}
