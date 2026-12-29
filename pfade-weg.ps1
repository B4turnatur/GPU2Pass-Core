# Ersetzt die Pfade dieses Rechners in den Rust-Programmen (Fehlermeldungen und PDB-Verweis) durch neutrale Namen, siehe F-060.
# Wird von bauen.ps1 und setup-bauen.ps1 geladen.
$sep = [char]0x1f
$env:CARGO_ENCODED_RUSTFLAGS = @(
  "--remap-path-prefix=$env:USERPROFILE=home"
  "--remap-path-prefix=$(if ($env:CARGO_HOME) { $env:CARGO_HOME } else { "$env:USERPROFILE\.cargo" })=cargo"
  "--remap-path-prefix=$(Split-Path $PSScriptRoot)=gpu2pass"
  '-Clink-arg=/PDBALTPATH:%_PDB%'
) -join $sep
