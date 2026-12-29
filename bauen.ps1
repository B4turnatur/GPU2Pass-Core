# Builds the app and the GPU helper and puts both into dist\.
# Run in the project folder:  powershell -ExecutionPolicy Bypass -File bauen.ps1
$ErrorActionPreference = 'Stop'
$env:Path = "$env:USERPROFILE\.cargo\bin;$env:Path"
Set-Location $PSScriptRoot
. .\pfade-weg.ps1      # no paths of this computer inside the .exe
cargo build --release
if ($LASTEXITCODE -ne 0) { throw "Build failed, see the messages above." }
New-Item -ItemType Directory -Force dist | Out-Null
Copy-Item target\release\gpu2pass-core.exe dist\ -Force
cmd /c native\bauen.bat
if ($LASTEXITCODE -ne 0) { throw "Building g2pnv failed." }
Copy-Item native\build\g2pnv.exe, native\build\*.dll dist\ -Force
"Done: $((Resolve-Path dist\gpu2pass-core.exe).Path)"
