# All toolchain settings are scoped to this invocation.
$ErrorActionPreference = 'Stop'
$previousMoon = $env:MOON_HOME
$previousPath = $env:PATH
Push-Location -LiteralPath $PSScriptRoot
try {
  if (Test-Path -LiteralPath '.toolchain/bin/moon.exe') {
    $env:MOON_HOME = Join-Path $PSScriptRoot '.toolchain'
    $env:PATH = (Join-Path $env:MOON_HOME 'bin') + ';' + $env:PATH
  }
  moon version
  if ($LASTEXITCODE) { throw 'MoonBit is unavailable' }
  foreach ($target in 'wasm-gc','js') {
    moon check --target $target --deny-warn
    if ($LASTEXITCODE) { throw "moon check ($target) failed" }
    moon test --target $target --deny-warn
    if ($LASTEXITCODE) { throw "moon test ($target) failed" }
  }
  moon build cmd/web --target js --release --deny-warn
  if ($LASTEXITCODE) { throw 'Build failed' }
  node build-demo.mjs
  if ($LASTEXITCODE) { throw 'Offline page build failed' }
  node test-cli.mjs
  if ($LASTEXITCODE) { throw 'Smoke test failed' }
} finally {
  $env:MOON_HOME = $previousMoon
  $env:PATH = $previousPath
  Pop-Location
}

