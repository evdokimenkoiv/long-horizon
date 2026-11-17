param([switch]$CreateUploadKey)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$kit = Join-Path $root '.local/android-kit'
$javaDir = (Get-ChildItem -LiteralPath $kit -Directory -Filter 'jdk-17*' | Select-Object -First 1).FullName
$bundletool = (Get-ChildItem -Path "$kit/*/bundletool-all-*.jar" -File | Select-Object -First 1).FullName
if (!$javaDir -or !$bundletool) { throw 'Install JDK 17 and Google bundletool in .local/android-kit first.' }
$env:JAVA_HOME = $javaDir
$env:ANDROID_HOME = Join-Path $kit 'sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_USER_HOME = Join-Path $root '.local/gradle-cache'
$env:Path = (Join-Path $javaDir 'bin') + ';' + $env:Path
$signDir = Join-Path $root '.local/play-signing'
$taskAlias = 'long-horizon-upload'
$taskKey = Join-Path $signDir 'upload.p12'
$dpapi = Join-Path $signDir 'upload.dpapi'
$scratch = Join-Path $root ('.local/play-build/'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $scratch -Force
$signed = Join-Path $scratch 'signed.aab'
$unsigned = Join-Path $scratch 'unsigned.aab'
$envName = 'LONG_HORIZON_UPLOAD_PASSWORD'
$external = $env:LONG_HORIZON_UPLOAD_KEY
$ownedPassword = !$external
$previousGradleOptions = $env:GRADLE_OPTS
try {
    # A persistent Gradle daemon can keep the Godot console output pipe open.
    $env:GRADLE_OPTS = ("$previousGradleOptions -Dorg.gradle.daemon=false").Trim()
    if ($external) {
        $taskKey = (Resolve-Path -LiteralPath $external).Path
        $taskAlias = $env:LONG_HORIZON_UPLOAD_ALIAS
        if (!$taskAlias -or !$env:LONG_HORIZON_UPLOAD_PASSWORD) { throw 'Set the upload alias and password through the local environment.' }
    } else {
        if (!(Test-Path -LiteralPath $signDir) -and $CreateUploadKey) {
            $staging = Join-Path $scratch 'new-signing-key'
            $null = New-Item -ItemType Directory -Path $staging
            $random = New-Object byte[] 32
            $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
            try { $rng.GetBytes($random) } finally { $rng.Dispose() }
            $env:LONG_HORIZON_UPLOAD_PASSWORD = [Convert]::ToBase64String($random)
            $secret = ConvertTo-SecureString $env:LONG_HORIZON_UPLOAD_PASSWORD -AsPlainText -Force
            $stagedKey = Join-Path $staging 'upload.p12'
            $stagedPassword = Join-Path $staging 'upload.dpapi'
            try {
                ConvertFrom-SecureString $secret | Set-Content -LiteralPath $stagedPassword -Encoding ascii
                & "$javaDir/bin/keytool.exe" -genkeypair -storetype PKCS12 -keyalg RSA -keysize 3072 -validity 10000 -keystore $stagedKey -alias $taskAlias -dname 'CN=Long Horizon Upload' -storepass:env $envName
                if ($LASTEXITCODE -ne 0) { throw 'Upload key creation failed.' }
                [IO.Directory]::Move($staging,$signDir)
            } finally {
                foreach ($file in @($stagedKey,$stagedPassword)) {
                    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
                }
            }
        } else {
            if (!(Test-Path -LiteralPath $taskKey) -or !(Test-Path -LiteralPath $dpapi)) { throw 'Provide the existing upload key, or use -CreateUploadKey for the first build.' }
            $secret = (Get-Content -LiteralPath $dpapi -Raw).Trim() | ConvertTo-SecureString
            $env:LONG_HORIZON_UPLOAD_PASSWORD = [Net.NetworkCredential]::new('',$secret).Password
        }
    }
    $godot = Join-Path $root '.local/godot/Godot_v4.7.2-stable_win64_console.exe'
    $install = @()
    if (!(Test-Path -LiteralPath (Join-Path $root 'android/.build_version'))) { $install += '--install-android-build-template' }
    & $godot --headless --path $root --log-file (Join-Path $scratch 'godot.log') @install --export-release 'Google Play' $unsigned *> (Join-Path $scratch 'export.log')
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $unsigned)) { throw "Godot export failed. See $scratch/export.log." }
    & "$javaDir/bin/jarsigner.exe" -keystore $taskKey -storepass:env $envName -digestalg SHA-256 -signedjar $signed $unsigned $taskAlias
    if ($LASTEXITCODE -ne 0) { throw 'AAB signing failed.' }
    & "$javaDir/bin/jarsigner.exe" -verify $signed
    if ($LASTEXITCODE -ne 0) { throw 'AAB signature verification failed.' }
    & "$javaDir/bin/java.exe" -jar $bundletool validate "--bundle=$signed" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Google bundletool validation failed.' }
    $dest = Join-Path $root 'builds/android'
    $null = New-Item -ItemType Directory -Path $dest -Force
    $preset = Get-Content -LiteralPath (Join-Path $root 'export_presets.cfg') -Raw
    $out = [regex]::Match($preset,'export_path="builds/android/([^"/]+[.]aab)"').Groups[1].Value
    if (!$out) { throw 'Missing Google Play bundle path in export_presets.cfg.' }
    $target = Join-Path $dest $out
    if (Test-Path -LiteralPath $target) {
        [IO.File]::Replace($signed,$target,[Management.Automation.Language.NullString]::Value)
    } else {
        [IO.File]::Move($signed,$target)
    }
    Get-FileHash -LiteralPath $target -Algorithm SHA256
} finally {
    $env:GRADLE_OPTS = $previousGradleOptions
    if ($ownedPassword) { Remove-Item -LiteralPath "Env:$envName" -ErrorAction SilentlyContinue }
}
