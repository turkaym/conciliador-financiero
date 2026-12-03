param(
    [string]$PostgresImage = "postgres:16",
    [string]$PythonPath = ""
)

$ErrorActionPreference = "Stop"
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$containerName = "fdc02-postgres-$PID-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
$password = [guid]::NewGuid().ToString("N")
$databaseName = "fdc02_trigger_test"
$dockerAvailable = $false
$containerStarted = $false
$previousTestUrl = $env:POSTGRES_TEST_URL

function Assert-LastExitCode {
    param([string]$Action)

    if ($LASTEXITCODE -ne 0) {
        throw "$Action failed with exit code $LASTEXITCODE."
    }
}

$pythonExecutable = $PythonPath
if (-not $pythonExecutable) {
    $pythonCandidates = @(
        (Join-Path $repositoryRoot "backend\.venv\Scripts\python.exe"),
        (Join-Path $repositoryRoot "backend/.venv/bin/python")
    )
    $pythonExecutable = $pythonCandidates |
        Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
        Select-Object -First 1
}
if (-not $pythonExecutable) {
    $pythonExecutable = (Get-Command python -ErrorAction Stop).Source
}

try {
    & docker version --format "{{.Server.Version}}" | Out-Null
    Assert-LastExitCode "Docker availability check"
    $dockerAvailable = $true

    $containerId = & docker run --detach --rm `
        --name $containerName `
        --env "POSTGRES_PASSWORD=$password" `
        --env "POSTGRES_DB=$databaseName" `
        --publish "127.0.0.1::5432" `
        $PostgresImage
    Assert-LastExitCode "PostgreSQL container startup"
    $containerStarted = $true
    Write-Host "Started isolated PostgreSQL container $containerName ($containerId)."

    $ready = $false
    for ($attempt = 1; $attempt -le 30; $attempt++) {
        & docker exec $containerName pg_isready --username postgres --dbname $databaseName | Out-Null
        if ($LASTEXITCODE -eq 0) {
            $ready = $true
            break
        }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) {
        throw "PostgreSQL did not become ready within 30 seconds."
    }

    $postgresVersion = & docker exec $containerName `
        psql --username postgres --dbname $databaseName --tuples-only --no-align `
        --command "SHOW server_version"
    Assert-LastExitCode "PostgreSQL version check"
    Write-Host "PostgreSQL version: $($postgresVersion.Trim())"

    $portMapping = & docker port $containerName "5432/tcp"
    Assert-LastExitCode "PostgreSQL port discovery"
    if ($portMapping -notmatch ':(\d+)\s*$') {
        throw "Could not parse PostgreSQL port mapping: $portMapping"
    }
    $hostPort = $Matches[1]
    $env:POSTGRES_TEST_URL = "postgresql://postgres:$password@127.0.0.1:$hostPort/$databaseName"

    & $pythonExecutable -m pytest `
        (Join-Path $repositoryRoot "backend\tests\integration\test_postgresql_triggers.py") `
        -m postgresql `
        -q
    Assert-LastExitCode "PostgreSQL trigger integration test"
}
finally {
    if ($null -eq $previousTestUrl) {
        Remove-Item Env:POSTGRES_TEST_URL -ErrorAction SilentlyContinue
    }
    else {
        $env:POSTGRES_TEST_URL = $previousTestUrl
    }

    if ($containerStarted) {
        & docker rm --force $containerName | Out-Null
        Assert-LastExitCode "PostgreSQL container cleanup"
    }

    if ($dockerAvailable) {
        $remainingContainer = & docker ps --all `
            --filter "name=^/$containerName$" `
            --format "{{.Names}}"
        Assert-LastExitCode "PostgreSQL cleanup verification"
        if ($remainingContainer) {
            throw "Cleanup failed; container still exists: $remainingContainer"
        }
        Write-Host "Cleanup confirmed: container $containerName was removed."
    }
}
