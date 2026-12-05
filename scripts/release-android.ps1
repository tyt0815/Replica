param([Parameter(Mandatory)][string]$NotesFile)

$ErrorActionPreference = 'Stop'
$notes = Get-Content -LiteralPath (Resolve-Path -LiteralPath $NotesFile).Path -Raw -Encoding UTF8
$root = Split-Path $PSScriptRoot -Parent
$api = 'https://api.github.com/repos/tyt0815/Replica'
function Invoke-ReleaseApi([string]$Method, [string]$Uri, $Body) {
    $parameters = @{ Method = $Method; Uri = $Uri; Headers = $script:releaseHeaders }
    if ($null -ne $Body) {
        $parameters.ContentType = 'application/json; charset=utf-8'
        $parameters.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 10))
    }
    Invoke-RestMethod @parameters
}
Push-Location $root
try {
    $changes = git status --porcelain
    if ($LASTEXITCODE -or $changes) { throw 'Release needs a clean working tree' }
    $head = git rev-parse HEAD
    $remote = git ls-remote origin refs/heads/main
    if ($LASTEXITCODE -or !("$remote".StartsWith("$head`t"))) { throw 'Push the tested commit to main first' }
    $credentialLines = "protocol=https`nhost=github.com`n`n" | git -c credential.interactive=never credential fill 2>$null
    if ($LASTEXITCODE) { throw 'GitHub Git credentials unavailable' }
    $credential = @{}
    foreach ($line in $credentialLines) {
        if ($line -match '^([^=]+)=(.*)$') { $credential[$matches[1]] = $matches[2] }
    }
    if (!$credential['password']) { throw 'GitHub Git credential has no token' }
    $script:releaseHeaders = @{ Authorization = 'Bearer ' + $credential['password']; Accept = 'application/vnd.github+json'; 'User-Agent' = 'Replica-release' }
    $credential.Clear()
    $credentialLines = $null
    $version = (Select-String '^version:\s*(\d+\.\d+\.\d+)\+' apps/replica/pubspec.yaml).Matches[0].Groups[1].Value
    $tag = "v$version"
    $file = "Replica-$version-release.apk"
    $release = $null
    for ($page = 1; ; $page++) {
        $releases = @(Invoke-ReleaseApi 'GET' "$api/releases?per_page=100&page=$page")
        $release = $releases | Where-Object tag_name -eq $tag | Select-Object -First 1
        if ($release -or $releases.Count -lt 100) { break }
    }
    if ($release -and !$release.draft) { throw "$tag already published" }
    & "$PSScriptRoot/check-android.ps1"
    $tagRef = git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}"
    if ($LASTEXITCODE) { throw 'Cannot read remote tags' }
    if ($tagRef) {
        $peeled = @($tagRef | Where-Object { $_ -match '\^\{\}$' })
        $target = if ($peeled.Count) { $peeled[0] } else { @($tagRef)[0] }
        if ($target -notmatch "^$head\s") { throw 'Tag points to another commit' }
    } else {
        git push origin "${head}:refs/tags/$tag"
        if ($LASTEXITCODE) { throw 'Tag push failed' }
    }
    if (!$release) {
        $release = Invoke-ReleaseApi 'POST' "$api/releases" @{ tag_name = $tag; name = "Replica $version"; body = $notes; draft = $true }
    }
    foreach ($assetName in @($file, "$file.sha256")) {
        foreach ($asset in ($release.assets | Where-Object name -eq $assetName)) {
            Invoke-ReleaseApi 'DELETE' "$api/releases/assets/$($asset.id)" | Out-Null
        }
        $upload = $release.upload_url -replace '\{.*$', ''
        $uploadUri = $upload + '?name=' + [Uri]::EscapeDataString($assetName)
        Invoke-RestMethod -Method Post -Uri $uploadUri -Headers $script:releaseHeaders -ContentType 'application/octet-stream' -InFile "dist/$assetName" | Out-Null
    }
    $expected = (Get-FileHash "dist/$file").Hash.ToLowerInvariant()
    function Confirm-Assets {
        $current = Invoke-ReleaseApi 'GET' "$api/releases/$($release.id)"
        $temp = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString()))
        try {
            foreach ($assetName in @($file, "$file.sha256")) {
                $asset = $current.assets | Where-Object name -eq $assetName
                if (@($asset).Count -ne 1) { throw "Missing or duplicate asset: $assetName" }
                if ($current.draft) {
                    $downloadHeaders = $script:releaseHeaders.Clone()
                    $downloadHeaders.Accept = 'application/octet-stream'
                    Invoke-WebRequest -UseBasicParsing -Uri ($asset.url + '?verification=' + [guid]::NewGuid()) -Headers $downloadHeaders -OutFile "$temp/$assetName"
                } else {
                    Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile "$temp/$assetName"
                }
            }
            if ((Get-FileHash "$temp/$file").Hash.ToLowerInvariant() -ne $expected -or
                (Get-Content "$temp/$file.sha256") -ne "$expected  $file") { throw 'Uploaded assets do not match' }
        } finally {
            foreach ($assetName in @($file, "$file.sha256")) {
                $path = Join-Path $temp.FullName $assetName
                if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
            }
            [IO.Directory]::Delete($temp.FullName)
        }
    }
    Confirm-Assets
    $published = Invoke-ReleaseApi 'PATCH' "$api/releases/$($release.id)" @{ draft = $false; make_latest = 'true'; body = $notes }
    Confirm-Assets
    if ($published.draft -or $published.tag_name -ne $tag) { throw 'Published release metadata mismatch' }
    $latest = Invoke-ReleaseApi 'GET' "$api/releases/latest"
    if ($latest.id -ne $published.id) { throw 'Latest release does not match published release' }
    $publishedTag = git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}"
    if ($LASTEXITCODE -or ($publishedTag -join "`n") -notmatch "(?m)^$head\s") { throw 'Published tag commit mismatch' }
    Write-Output $published.html_url
    Write-Output "Assets: $file, $file.sha256"
    Write-Output "Tag: $tag; commit: $head; SHA-256: $expected"
} finally {
    $script:releaseHeaders = $null
    Pop-Location
}
