param(
    [string]$BackendPython
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repositoryRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$defaultBackendPython = Join-Path $repositoryRoot "backend\.venv\Scripts\python.exe"
$selectedBackendPython = if ([string]::IsNullOrWhiteSpace($BackendPython)) {
    $defaultBackendPython
} elseif ([System.IO.Path]::IsPathRooted($BackendPython)) {
    $BackendPython
} else {
    Join-Path $repositoryRoot $BackendPython
}
$backendTests = Join-Path $repositoryRoot "backend\tests"
$frontendPackage = Join-Path $repositoryRoot "frontend\package.json"
$npm = Get-Command "npm.cmd" -ErrorAction SilentlyContinue

if (-not (Test-Path -LiteralPath $selectedBackendPython -PathType Leaf)) {
    throw "Selected backend Python executable was not found at '$selectedBackendPython'. Create the environment and install backend[test], or pass a valid -BackendPython path."
}
$selectedBackendPython = (Resolve-Path -LiteralPath $selectedBackendPython).Path

if (-not (Test-Path -LiteralPath $backendTests -PathType Container)) {
    throw "Backend tests were not found at '$backendTests'. Confirm the repository checkout is complete."
}

if (-not (Test-Path -LiteralPath $frontendPackage -PathType Leaf)) {
    throw "Frontend package manifest was not found at '$frontendPackage'. Confirm the repository checkout is complete."
}

if ($null -eq $npm) {
    throw "npm.cmd is not available on PATH. Install Node.js 22 with npm and open a new PowerShell session."
}

$locationChanged = $false
try {
    Push-Location -LiteralPath $repositoryRoot
    $locationChanged = $true

    Write-Host "[1/3] Running backend pytest suite..."
    & $selectedBackendPython -m pytest "backend\tests" -q
    if ($LASTEXITCODE -ne 0) {
        throw "Backend pytest failed with exit code $LASTEXITCODE. Review the pytest output above."
    }

    Write-Host "[2/3] Running frontend Vitest suite..."
    & $npm.Source --prefix frontend test
    if ($LASTEXITCODE -ne 0) {
        throw "Frontend Vitest failed with exit code $LASTEXITCODE. Review the Vitest output above."
    }

    Write-Host "[3/3] Building frontend production bundle..."
    & $npm.Source --prefix frontend run build
    if ($LASTEXITCODE -ne 0) {
        throw "Frontend production build failed with exit code $LASTEXITCODE. Review the build output above."
    }

    Write-Host "All quality checks passed:"
    Write-Host "- Backend pytest suite"
    Write-Host "- Frontend Vitest suite"
    Write-Host "- Frontend production build"
}
finally {
    if ($locationChanged) {
        Pop-Location
    }
}
