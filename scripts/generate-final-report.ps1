param(
    [string]$SourcePath = "docs/informe-final-conciliador.html",
    [string]$OutputPath = "docs/informe-final-conciliador.pdf"
)

$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$source = [System.IO.Path]::GetFullPath((Join-Path $repositoryRoot $SourcePath))
$output = [System.IO.Path]::GetFullPath((Join-Path $repositoryRoot $OutputPath))

if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "Report source not found: $source"
}

$browserCandidates = @(
    @{ Name = "Microsoft Edge"; Path = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" },
    @{ Name = "Microsoft Edge"; Path = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" },
    @{ Name = "Google Chrome"; Path = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" },
    @{ Name = "Google Chrome"; Path = "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe" }
)
$browser = $browserCandidates | Where-Object { Test-Path -LiteralPath $_.Path -PathType Leaf } | Select-Object -First 1
if ($null -eq $browser) {
    throw "No supported local browser was found. Install Microsoft Edge or Google Chrome before generating the report."
}

$outputDirectory = Split-Path -Parent $output
if (-not (Test-Path -LiteralPath $outputDirectory -PathType Container)) {
    throw "Output directory not found: $outputDirectory"
}

$profile = Join-Path $env:TEMP ("conciliador-report-" + [guid]::NewGuid().ToString("N"))
try {
    New-Item -ItemType Directory -Path $profile | Out-Null
    if (Test-Path -LiteralPath $output) {
        Remove-Item -LiteralPath $output -Force
    }

    $sourceUri = ([System.Uri]$source).AbsoluteUri
    $arguments = @(
        "--headless=new",
        "--disable-gpu",
        "--no-pdf-header-footer",
        "--user-data-dir=$profile",
        "--print-to-pdf=$output",
        $sourceUri
    )
    $process = Start-Process -FilePath $browser.Path -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
    if ($process.ExitCode -ne 0) {
        throw "$($browser.Name) failed with exit code $($process.ExitCode)."
    }
    if (-not (Test-Path -LiteralPath $output -PathType Leaf)) {
        throw "$($browser.Name) exited successfully but did not create: $output"
    }

    $bytes = [System.IO.File]::ReadAllBytes($output)
    if ($bytes.Length -lt 10240) {
        throw "Generated PDF is unexpectedly small ($($bytes.Length) bytes): $output"
    }
    $signature = [System.Text.Encoding]::ASCII.GetString($bytes, 0, 5)
    if ($signature -ne "%PDF-") {
        throw "Generated file does not have a PDF signature: $output"
    }

    $version = (Get-Item -LiteralPath $browser.Path).VersionInfo.ProductVersion
    Write-Output "Generated: $output"
    Write-Output "Browser: $($browser.Name) $version"
    Write-Output "Size: $($bytes.Length) bytes"
    Write-Output "Signature: $signature"
}
finally {
    if (Test-Path -LiteralPath $profile) {
        Remove-Item -LiteralPath $profile -Recurse -Force -ErrorAction SilentlyContinue
    }
}
