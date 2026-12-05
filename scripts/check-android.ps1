param([ValidateSet('debug', 'release')][string]$Mode = 'release')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$toolDir = @("$root/.tools", "$root/../ReplicaMusic/.tools") |
    Where-Object { Test-Path "$_/flutter/bin/flutter.bat" } | Select-Object -First 1
if ($toolDir -and !(Get-Command flutter -ErrorAction SilentlyContinue)) {
    $toolDir = (Resolve-Path $toolDir).Path
    $env:PATH = "$toolDir/flutter/bin;$env:PATH"
    $env:JAVA_HOME = "$toolDir/jdk-21"
    $env:ANDROID_HOME = "$toolDir/android-sdk"
    $env:ANDROID_NDK_ROOT = "$toolDir/android-sdk/ndk/28.2.13676358"
    $env:GRADLE_USER_HOME = "$toolDir/gradle"
    $env:PUB_CACHE = "$toolDir/pub-cache"
    if (Test-Path "$toolDir/mingw64/bin") { $env:MINGW_HOME = "$toolDir/mingw64" }
}
$toolComponents = @{
    JAVA_HOME = 'jdk-21'
    ANDROID_HOME = 'android-sdk'
    ANDROID_NDK_ROOT = 'android-sdk/ndk/28.2.13676358'
    MINGW_HOME = 'mingw64'
}
foreach ($name in $toolComponents.Keys) {
    $configured = [Environment]::GetEnvironmentVariable($name)
    if ($configured -and (Test-Path -LiteralPath $configured)) { continue }
    $component = $toolComponents[$name]
    $candidate = @("$root/.tools/$component", "$root/../ReplicaMusic/.tools/$component") |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($candidate) { [Environment]::SetEnvironmentVariable($name, (Resolve-Path -LiteralPath $candidate).Path) }
}
if (!(Get-Command cmake -ErrorAction SilentlyContinue)) {
    $cmakeDir = @(
        "$env:ANDROID_HOME/cmake/*/bin",
        "$env:LOCALAPPDATA/Android/Sdk/cmake/*/bin"
    ) | ForEach-Object { Get-Item $_ -ErrorAction SilentlyContinue } | Select-Object -First 1
    if ($cmakeDir) { $env:PATH = "$($cmakeDir.FullName);$env:PATH" }
}
$env:CMAKE_GENERATOR = 'Ninja'

Add-Type -AssemblyName System.IO.Compression.FileSystem
$ymusicTag = 'release-v4.0.27'
$ymusicNativeLibs = @(
    'libavcodec.so', 'libavdevice.so', 'libavfilter.so', 'libavformat.so', 'libavutil.so',
    'libffmpeg.so', 'libmseffmpegjni.so', 'libswresample.so', 'libswscale.so'
)
$ymusicApks = @(
    @('arm64-v8a', 'YMusic-4.0.27-android-arm64.apk', 'fd6889c8882c916a2def2660893f398f96bdbf08c20065ae8954a8bcc599f4a9'),
    @('x86_64', 'YMusic-4.0.27-android-x86_64.apk', 'c2dada001bb7aa133f2d5e9d31dbbc49c01bae3d40614e11d51d55a2b0c9b9ab')
)
$nativeCacheDir = Join-Path $root '.tools/ymusic-native-cache'
foreach ($t in $ymusicApks) {
    $abi = $t[0]; $asset = $t[1]; $expectedHash = $t[2]
    $destDir = Join-Path $root "apps/replica/android/app/src/main/jniLibs/$abi"
    $stampFile = Join-Path $destDir '.ymusic-native.sha256'
    $allPresent = (Test-Path -LiteralPath $stampFile) -and
        ((Get-Content -LiteralPath $stampFile -Raw).Trim() -eq $expectedHash) -and
        ($ymusicNativeLibs | ForEach-Object { Test-Path -LiteralPath (Join-Path $destDir $_) } | Where-Object { !$_ }).Count -eq 0
    if (!$allPresent) {
        New-Item -ItemType Directory -Path $nativeCacheDir -Force | Out-Null
        $cachedApk = Join-Path $nativeCacheDir $asset
        if (!(Test-Path -LiteralPath $cachedApk) -or
            (Get-FileHash $cachedApk -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedHash) {
            $url = "https://github.com/ymusic-io/YMusicV4/releases/download/$ymusicTag/$asset"
            Invoke-WebRequest -Uri $url -OutFile $cachedApk
            $actualHash = (Get-FileHash $cachedApk -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actualHash -ne $expectedHash) {
                Remove-Item -LiteralPath $cachedApk -Force
                throw "SHA-256 mismatch for $asset ($actualHash)"
            }
        }
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        $zip = [IO.Compression.ZipFile]::OpenRead($cachedApk)
        try {
            foreach ($lib in $ymusicNativeLibs) {
                $entry = $zip.GetEntry("lib/$abi/$lib")
                if (!$entry) { throw "Missing lib/$abi/$lib in $asset" }
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $destDir $lib), $true)
            }
        } finally {
            $zip.Dispose()
        }
        Set-Content -LiteralPath $stampFile -Value $expectedHash -Encoding Ascii
    }
}

function Invoke-Checked($command, [string[]]$arguments) {
    $resolvedCommand = Get-Command $command -ErrorAction Stop
    $ErrorActionPreference = 'Continue'
    & $resolvedCommand @arguments
    if ($LASTEXITCODE -ne 0) { throw "$command $arguments failed ($LASTEXITCODE)" }
}

Push-Location "$root/apps/replica"
try {
    Invoke-Checked flutter @('pub', 'get')
    Invoke-Checked dart @('format', '--output=none', '--set-exit-if-changed', 'lib', 'test')
    Invoke-Checked flutter @('analyze')
    Invoke-Checked flutter @('test')
    Invoke-Checked flutter @('build', 'apk', "--$Mode", '--target-platform', 'android-arm64,android-x64')

    $versionLine = Select-String '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$' pubspec.yaml
    if (!$versionLine) { throw 'Expected version MAJOR.MINOR.PATCH+BUILD in pubspec.yaml' }
    $version = $versionLine.Matches[0].Groups[1].Value
    $buildNumber = $versionLine.Matches[0].Groups[2].Value
    $apk = "build/app/outputs/flutter-apk/app-$Mode.apk"
    $sdkLine = Select-String '^sdk\.dir=(.+)$' android/local.properties
    $sdk = $sdkLine.Matches[0].Groups[1].Value.Replace('\\', '\').Replace('\:', ':')
    $aapt = Get-ChildItem "$sdk/build-tools/*/aapt.exe" |
        Where-Object { $_.Directory.Name -match '^\d+\.\d+\.\d+$' } |
        Sort-Object { [version]$_.Directory.Name } -Descending | Select-Object -First 1
    if (!$aapt) { throw 'Android SDK Build Tools (aapt.exe) missing' }
    $badging = & $aapt.FullName dump badging $apk
    if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect APK' }
    $identity = $badging | Where-Object { $_ -like 'package:*' } | Select-Object -First 1
    if ($Mode -eq 'release') {
        $signatures = & (Join-Path $aapt.DirectoryName 'apksigner.bat') verify --print-certs $apk
        $fingerprint = '4b61423c90f3781d8f9b52ebbe80efb7412dafb9bc0175fdbf31223cbcdf5cd0'
        if ($LASTEXITCODE -ne 0 -or $signatures -notcontains "Signer #1 certificate SHA-256 digest: $fingerprint") {
            throw 'Release APK signing certificate mismatch'
        }
    }
    if (!$identity -or !$identity.Contains("name='io.replicamedia.replica'") -or
        !$identity.Contains("versionName='$version'") -or !$identity.Contains("versionCode='$buildNumber'")) {
        throw "Unexpected APK identity: $identity"
    }
    $dest = Join-Path $root 'dist'
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    $name = "Replica-$version-$Mode.apk"
    Copy-Item -LiteralPath $apk -Destination "$dest/$name"
    $hash = (Get-FileHash "$dest/$name" -Algorithm SHA256).Hash.ToLowerInvariant()
    Set-Content -LiteralPath "$dest/$name.sha256" -Value "$hash  $name" -Encoding Ascii
    Write-Output "$dest/$name"
} finally {
    Pop-Location
}
