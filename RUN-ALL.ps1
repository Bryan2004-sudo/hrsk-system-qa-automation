$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Test-Path '.venv\Scripts\python.exe')) {
    python -m venv .venv
    if ($LASTEXITCODE -ne 0) { throw 'Python virtual environment creation failed.' }
}
$python = '.\.venv\Scripts\python.exe'
& $python -m pip install -r requirements-phase5.txt
if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed; see terminal output.' }
& $python -m tools.run_all
exit $LASTEXITCODE
