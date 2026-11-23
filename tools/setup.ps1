$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path -Parent $PSScriptRoot
$taskDestination = Join-Path $taskRoot '.local\godot'
New-Item -ItemType Directory -Force -Path $taskDestination | Out-Null
$taskZip = Join-Path $taskDestination 'godot.zip'
$taskUrl = 'https://downloads.godotengine.org/?flavor=stable&platform=windows.64&slug=win64.exe.zip&version=4.7.2'
Invoke-WebRequest -Uri $taskUrl -OutFile $taskZip
Expand-Archive -LiteralPath $taskZip -DestinationPath $taskDestination -Force
New-Item -ItemType File -Force -Path (Join-Path $taskDestination '_sc_') | Out-Null
Write-Output 'Godot 4.7.2 ready. Run tools/run.ps1.'
