# Llama Model Download Manager
# Version: 1.3
# Author: Frank Wu
# Copyright (c) 2026 Frank Wu
# Licensed under the GNU General Public License v3.0
# SPDX-License-Identifier: GPL-3.0-only
#
[CmdletBinding()]
param([string]$Repo, [string]$Router = 'http://127.0.0.1:9931', [int]$PollSeconds = 3, [ValidateRange(0,2147483647)][int]$TimeoutMinutes = 0, [switch]$SidecarOnly, [switch]$ListOnly, [switch]$Details)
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
# Cache discovery follows llama.cpp b12826. Only use local cache evidence for loopback Routers.
function Get-LocalSnapshotPath($routerUrl, $repoId, $revision) {
    try {
        $uri = [Uri]$routerUrl
        if (-not $uri.IsAbsoluteUri -or -not $uri.IsLoopback -or $revision -notmatch '^[a-fA-F0-9]{40}$') { return $null }
        $root = $null
        foreach ($name in @('LLAMA_CACHE','HF_HUB_CACHE','HUGGINGFACE_HUB_CACHE')) {
            $value = [Environment]::GetEnvironmentVariable($name)
            if ($value) { $root = $value; break }
        }
        if (-not $root) {
            if ($env:HF_HOME) { $root = Join-Path $env:HF_HOME 'hub' }
            elseif ($env:XDG_CACHE_HOME) { $root = Join-Path $env:XDG_CACHE_HOME 'huggingface\hub' }
            elseif ($env:USERPROFILE) { $root = Join-Path $env:USERPROFILE '.cache\huggingface\hub' }
        }
        if (-not $root) { return $null }
        $repoFolder = 'models--' + ($repoId -replace '/', '--')
        return (Join-Path (Join-Path (Join-Path $root $repoFolder) 'snapshots') $revision)
    } catch { return $null }
}
function Test-CachedGGUFGroup($snapshot, $group) {
    if (-not $snapshot -or -not $group.Count) { return $false }
    try {
        # A split group must include every shard exactly once.
        $ordered = @($group | Sort-Object File)
        if ($ordered[0].File -match '-(\d{5})-of-(\d{5})\.gguf$') {
            $count = [int]$Matches[2]
            if ($count -lt 1 -or $ordered.Count -ne $count) { return $false }
            for ($k=1; $k -le $count; $k++) {
                if ($ordered[$k-1].File -notmatch ('-{0:D5}-of-{1:D5}\.gguf$' -f $k,$count)) { return $false }
            }
        } elseif ($ordered.Count -ne 1) { return $false }
        $base = [IO.Path]::GetFullPath($snapshot).TrimEnd([char[]]@('\','/')) + [IO.Path]::DirectorySeparatorChar
        foreach ($file in $ordered) {
            if ($null -eq $file.Size -or [long]$file.Size -lt 4) { return $false }
            $relative = [string]$file.File
            if ([IO.Path]::IsPathRooted($relative) -or $relative -match '(^|[/\\])\.\.([/\\]|$)') { return $false }
            $path = [IO.Path]::GetFullPath((Join-Path $snapshot $relative))
            if (-not $path.StartsWith($base,[StringComparison]::OrdinalIgnoreCase)) { return $false }
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
            $fs = $null
            try {
                # Stream length follows the HF snapshot link to the real file.
                $fs = [IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
                if ($fs.Length -ne [long]$file.Size) { return $false }
                $magic = New-Object byte[] 4
                if ($fs.Read($magic,0,4) -ne 4 -or [Text.Encoding]::ASCII.GetString($magic) -cne 'GGUF') { return $false }
            } finally { if ($fs) { $fs.Dispose() } }
        }
        return $true
    } catch { return $false }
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
    Show-Section 'LLAMA / Model Download Manager v1.3'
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
    # Repository-level draft detection: explicit metadata or all GGUF files are auxiliary.
    # Do not infer draft-only from a single sidecar in a mixed repository.
    $artifactPattern = '(?i)(?:^|[/_.-])(mmproj|mtp|dflash2?|eagle3|dspark)(?=[/_.-]|$)'
    $eligible = @($files | Where-Object { $_.rfilename -notmatch '(?i)(imatrix|importance_matrix)' })
    $architecture = [string]$hf.gguf.architecture
    $draftMetadata = (@($hf.tags) -contains 'draft-model') -or ($architecture -match '^(?i:dflash2?|dspark|eagle3)$')
    $allAuxiliary = ($eligible.Count -gt 0 -and @($eligible | Where-Object { $_.rfilename -notmatch $artifactPattern }).Count -eq 0)
    $artifactOnly = $eligible.Count -gt 0 -and ($draftMetadata -or $allAuxiliary)
    $artifactLabel = if ($draftMetadata -or @($eligible | Where-Object { $_.rfilename -match '(?i)(?:^|[/_.-])(dflash2?|dspark|eagle3|mtp)(?=[/_.-]|$)' }).Count -gt 0) { 'Draft / Sidecar Only' } else { 'Sidecar Only' }
    if ($artifactOnly) {
        # Reuse exact-file grouping and verification; these are artifacts, not main models.
        $main = $eligible
        $sideFiles = @()
        $SidecarOnly = $false
    }

    # Group by exact repository path stem, not by quantization label.
    $quantPattern = '(?i)(?:^|[-_])((?:(?:UD|AD)-)?(?:IQ[1-4]_[A-Z0-9_]+|Q[2-8]_[A-Z0-9_]+|NVFP4|MXFP4|MXFP8|FP8|BF16|F16|F32|TQ[12]_0)(?:-[A-Z0-9_]+)*)$'
    $rows = @()
    foreach ($f in $main) {
        $stem = $f.rfilename -replace '\.gguf$','' -replace '-\d{5}-of-\d{5}$',''
        $leaf = ($stem -split '/')[-1]
        $quant = if ($leaf -match $quantPattern) { $Matches[1].ToUpperInvariant() } else { 'Unknown' }
        $cacheTag = if ($leaf -match '[-.]([A-Z0-9_]+)$') { $Matches[1].ToUpperInvariant() } else { '' }
        $rows += [pscustomobject]@{ Quant=$quant; File=$f.rfilename; Size=$f.size; Stem=$stem; CacheTag=$cacheTag }
    }
    $snapshot = Get-LocalSnapshotPath $Router $Repo $hf.sha
    $choices = @($rows | Group-Object Stem | ForEach-Object {
        $g = @($_.Group | Sort-Object File)
        $first = $g[0]; $tag = $first.Quant
        $id = "${Repo}:$tag"; $cacheId = "${Repo}:$($first.CacheTag)"
        # Mirror b12826 native tag matcher; never send ambiguous main-file choices to Router.
        $matches = @($rows | Where-Object { $_.File -match ('(^|[-./])' + [regex]::Escape($tag) + '[.-]') } | Select-Object -ExpandProperty Stem -Unique)
        $cacheMatches = @($rows | Where-Object { $_.CacheTag -eq $first.CacheTag } | Select-Object -ExpandProperty Stem -Unique)
        $preset = @($hf.siblings | Where-Object rfilename -eq 'preset.ini').Count -gt 0
        $useRouter = (-not $artifactOnly -and $tag -ne 'Unknown' -and $matches.Count -eq 1 -and $matches[0] -eq $first.Stem -and -not $preset)
        $existing = @($local | Where-Object id -eq $id)
        $size = if (@($g | Where-Object {$null -eq $_.Size}).Count -eq 0) { ($g | Measure-Object Size -Sum).Sum } else { $null }
        # Preserve authoritative active/incomplete status for an unambiguous Router request.
        # Never infer file availability merely from a normalized or colliding Cache ID.
        $status = if ($useRouter -and $existing.Count) { Get-DisplayStatus $existing[0] } else { '' }
        $statusSource = if ($status) { 'Router' } else { '' }
        if ($status -notin @('Downloading','Incomplete')) {
            # For renamed/colliding tags and Exact CLI, require exact local file evidence.
            if (-not $useRouter -or $tag -ne $first.CacheTag -or $cacheMatches.Count -gt 1 -or -not $status) {
                if (Test-CachedGGUFGroup $snapshot $g) { $status = 'Downloaded'; $statusSource = 'Cache' }
                elseif (-not $useRouter -or $tag -ne $first.CacheTag -or $cacheMatches.Count -gt 1) { $status = ''; $statusSource = '' }
            }
        }
        [pscustomobject]@{ Quant=$tag; Id=$id; CacheId=$cacheId; Size=$size; Files=$g; UseRouter=$useRouter; CacheCollision=(-not $artifactOnly -and $cacheMatches.Count -gt 1); CacheRenamed=(-not $artifactOnly -and $tag -ne $first.CacheTag); Status=$status; StatusSource=$statusSource }
    } | Sort-Object Quant, @{Expression={$_.Files[0].File}})
    if ($artifactOnly) { Show-Section '01 | DRAFT / SIDECAR SELECTION' } else { Show-Section '01 | MODEL SELECTION' }
    Write-Host "  Repository  : $Repo"
    if ($hf.sha) { Write-Host "  HF Revision : $($hf.sha.Substring(0,[Math]::Min(8,$hf.sha.Length)))" }
    if ($artifactOnly) {
        Write-Host "  Repository Type : $artifactLabel" -ForegroundColor Cyan
        Write-Host '  Exact artifact download; not a standalone inference model.' -ForegroundColor DarkGray
    } else { Write-Host '  [S] Sidecar only (exact native CLI download)' -ForegroundColor Cyan }
    Write-Host ('  {0,-3} {1,-19} {2,-10} {3,-19} {4}' -f 'ID','QUANT','SIZE','METHOD / STATUS','FILENAME') -ForegroundColor DarkGray
    $defaultIndex = -1
    $defaults = @($choices | Where-Object Quant -eq $requestedQuant)
    for($i=0;$i -lt $choices.Count;$i++) {
        $c=$choices[$i]
        if ($requestedQuant -and $defaults.Count -eq 1 -and $c.Quant -eq $requestedQuant) { $defaultIndex = $i }
        $method = if ($c.UseRouter) { 'Router ' } else { 'Exact CLI ' }
        $status = [string]$c.Status
        $marker = if ($c.CacheCollision) { ' *' } else { '' }
        $filename = $c.Files[0].File
        if ($c.Files.Count -gt 1) { $filename += " (+$($c.Files.Count-1) shards)" }
        Write-Host ('  {0,-3} {1,-19} {2,-10} {3}' -f ($i+1),$c.Quant,(Format-Size $c.Size),$method) -NoNewline
        if ($status) { Write-Host $status -ForegroundColor (Get-StatusColor $status) -NoNewline }
        if ($marker) { Write-Host $marker -ForegroundColor Yellow -NoNewline }
        $padding = ' ' * [Math]::Max(1,20-$method.Length-$status.Length-$marker.Length)
        Write-Host ($padding + $filename)
        if ($Details) {
            foreach($f in $c.Files) { Write-Host "       $($f.File)" -ForegroundColor Gray }
            if (-not $artifactOnly) { Write-Host "       Cache ID (predicted): $($c.CacheId)" -ForegroundColor DarkGray }
            if ($c.StatusSource) { Write-Host "       Status source: $($c.StatusSource)" -ForegroundColor DarkGray }
        }
    }
    if (@($choices | Where-Object CacheCollision).Count) { Write-Host '  * Cache ID collision: exact download does not guarantee separate Router identities.' -ForegroundColor Yellow }
    if ($ListOnly) { return }
    $chosen = $null
    if (-not $SidecarOnly) {
        while ($true) {
            $prompt = if ($defaultIndex -ge 0) { "Select model [$($defaultIndex+1)] / S=sidecar only / Q=cancel" } else { 'Select model / S=sidecar only / Q=cancel' }
            if ($artifactOnly) { $prompt = if ($defaultIndex -ge 0) { "Select artifact [$($defaultIndex+1)] / Q=cancel" } else { 'Select artifact / Q=cancel' } }
            $pick = (Read-Host $prompt).Trim()
            if ($pick -eq 'q') { return }
            if (-not $artifactOnly -and $pick -eq 's') { $SidecarOnly = $true; break }
            if (-not $pick -and $defaultIndex -ge 0) { $chosen=$choices[$defaultIndex]; break }
            $n=0
            if ([int]::TryParse($pick,[ref]$n) -and $n -ge 1 -and $n -le $choices.Count) { $chosen=$choices[$n-1]; break }
        }
    }
    if (-not $SidecarOnly -and $chosen.CacheCollision) {
        Write-Warning "Cache ID collision: $($chosen.CacheId). The selected file can be downloaded, but Router may merge model identities."
    }
    if ($SidecarOnly -or -not $chosen.UseRouter) {
        $targets = @()
        if (-not $SidecarOnly) {
            # Native downloader resolves all shards from the first shard.
            $first = $chosen.Files[0].File
            if ($first -match '-(\d{5})-of-(\d{5})\.gguf$') {
                $count = [int]$Matches[2]
                if ([int]$Matches[1] -ne 1 -or $chosen.Files.Count -ne $count) { throw 'Incomplete split GGUF metadata; refusing download.' }
                for ($k=1;$k -le $count;$k++) { if ($chosen.Files[$k-1].File -notmatch ('-{0:D5}-of-{1:D5}\.gguf$' -f $k,$count)) { throw 'Missing GGUF shard; refusing download.' } }
            }
            $targets += $first
        }
        # Exact mode does not use Router sidecar defaults. Explicit selection only.
        if ($sideFiles.Count) {
            Show-Section '02 | EXACT FILE DOWNLOAD'
            for ($i=0;$i -lt $sideFiles.Count;$i++) {
                $f = $sideFiles[$i]
                Write-Host ('  [{0}] {1} ({2})' -f ($i+1),$f.rfilename,(Format-Size $f.size)) -NoNewline
                if (Test-CachedGGUFGroup $snapshot @([pscustomobject]@{File=$f.rfilename; Size=$f.size})) {
                    Write-Host '  Downloaded' -ForegroundColor Green
                } else { Write-Host '' }
            }
            while ($true) {
                $pick=(Read-Host 'Sidecar file numbers (comma-separated), Enter=none, Q=cancel').Trim()
                if ($pick -eq 'q') { return }
                if (-not $pick) { break }
                $selected=@(); $valid=$true
                foreach($part in ($pick -split ',')) {
                    $n=0
                    if (-not [int]::TryParse($part.Trim(),[ref]$n) -or $n -lt 1 -or $n -gt $sideFiles.Count) { $valid=$false; break }
                    $selected += $sideFiles[$n-1].rfilename
                }
                if ($valid) { $targets += $selected; break }
            }
        }
        $targets=@($targets | Select-Object -Unique)
        if (-not $targets.Count) { Write-Host 'No files selected.'; return }
        if (@($hf.siblings | Where-Object rfilename -eq 'preset.ini').Count) { throw 'Repository contains preset.ini; this runtime can prioritize the preset over -hff. Exact CLI download refused.' }
        $exe=(Get-Command llama.exe -CommandType Application -ErrorAction Stop).Source
        if ($sideFiles.Count) { Show-Section '03 | DOWNLOAD REVIEW' } else { Show-Section '02 | DOWNLOAD REVIEW' }
        Write-Host 'Native llama download; standard Hugging Face cache. Native progress, not Router SSE.'
        if ($artifactOnly) { Write-Host 'Draft / sidecar artifact only; not a standalone inference model.' -ForegroundColor Yellow } else { Write-Host 'Router cache IDs may still collapse custom quant tags; exact download does not fix upstream identity.' -ForegroundColor Yellow }
        foreach($file in $targets) { Write-Host "  llama download -hf $Repo -hff `"$file`" --no-mmproj" }
        if ((Read-Host 'Download exact files? [y/N]') -notmatch '^(y|yes)$') { return }
        # Refresh status to avoid racing an existing Router download for this repository.
        $active=@((Invoke-RestMethod "$Router/models" -TimeoutSec 5).data | Where-Object { $_.id -like "$Repo*" -and $_.status.value -eq 'downloading' })
        if ($active.Count) { throw 'A Router download is active for this repository. Finish it before using exact CLI mode.' }
        foreach($file in $targets) {
            & $exe download -hf $Repo -hff $file --no-mmproj
            if ($LASTEXITCODE -ne 0) { throw "Native download failed ($LASTEXITCODE): $file" }
        }
        if ($artifactOnly) {
            $verified = Test-CachedGGUFGroup $snapshot $chosen.Files
            if ($verified) { Write-Host 'Artifact downloaded (local cache verified).' -ForegroundColor Green }
            else { Write-Host 'Native download completed; local cache verification unavailable.' -ForegroundColor Yellow }
        } else { Write-Host 'Native download command(s) completed. Check cache files; Router IDs may require refresh.' -ForegroundColor Green }
        return
    }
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
        foreach($f in $variants){
            Write-Host ('    {0} ({1})' -f $f.rfilename,(Format-Size $f.size)) -ForegroundColor Gray -NoNewline
            if (Test-CachedGGUFGroup $snapshot @([pscustomobject]@{File=$f.rfilename; Size=$f.size})) {
                Write-Host '  Downloaded' -ForegroundColor Green
            } else { Write-Host '' }
        }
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
    if ($chosen.CacheRenamed) { Write-Warning "After cache refresh, Router may list this model as $($chosen.CacheId)." }
    if ($chosen.CacheCollision) { Write-Warning 'Cache identity is ambiguous; verify the actual file before loading or removing the model.' }
    foreach ($f in $chosen.Files) { Write-Host "Expected main file: $($f.File)" }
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
    $deadline = if ($TimeoutMinutes -gt 0) { (Get-Date).AddMinutes($TimeoutMinutes) } else { $null }
    $unmeasured = @{}; $seen = @{}; $history = @{}; $lastAdvance = @{}; $entry = $null
    $nextPoll = Get-Date; $nextDraw = Get-Date; $readTask = $null
    $state = 'waiting'; $eventState = ''; $sseFailed = $true
    $lastLines = 0; $lastSignature = ''; $lastPollError = ''
    $requestTask = $null; $nextConnect = Get-Date; $connectStarted = Get-Date
    $pendingSubmit = $true; $retry = $false; $online = $true; $acceptedAt = $null
    $requestError = ''; $finished = $false; $quit = $false; $stopped = $false
    while ($null -eq $deadline -or (Get-Date) -lt $deadline) {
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
    if ($null -ne $deadline -and -not $finished -and -not $quit) { Write-Warning 'Monitoring timeout; download may still be running.' }
    if ($finished -and $chosen.CacheRenamed) { Write-Host "Predicted cache ID after refresh: $($chosen.CacheId)" -ForegroundColor Yellow }
    if ($entry) { $entry | ConvertTo-Json -Depth 15 | Write-Verbose }
    if ($eventState) { Write-Verbose "Final SSE event: $eventState" }
} catch { Write-Host $_.Exception.Message -ForegroundColor Red } finally {
    if ($cancel) { $cancel.Cancel() }
    if ($client) { $client.Dispose() }
    if ($reader) { $reader.Dispose() }
    if ($streamResponse) { $streamResponse.Dispose() }
    if ($cancel) { $cancel.Dispose() }
}
