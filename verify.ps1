# Run with an installed MoonBit toolchain, or set MOON_HOME for this process.
$ErrorActionPreference = 'Stop'
$previousPath = $env:PATH
Push-Location -LiteralPath $PSScriptRoot
try {
  if ($env:MOON_HOME) {
    $env:PATH = (Join-Path $env:MOON_HOME 'bin') + ';' + $env:PATH
  }
  node verify.mjs
  if ($LASTEXITCODE) { throw 'TurnPair verification failed' }
} finally {
  $env:PATH = $previousPath
  Pop-Location
}
