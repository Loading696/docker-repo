# Run in PowerShell from the repository root. Only the clone is modified during tests.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
function Check-Native {
    if ($LASTEXITCODE -ne 0) { throw "Command failed: $LASTEXITCODE" }
}
docker info --format '{{.ServerVersion}}'
Check-Native
git rev-parse --verify HEAD
Check-Native
if (git status --porcelain --untracked-files=no) { throw 'Commit changes first.' }
$project = 'lab' + (Get-Date -Format yyyyMMddHHmmss)
$clone = Join-Path (Split-Path $PSScriptRoot) $project
git clone . $clone
Check-Native
$report = Join-Path $PSScriptRoot README.md
$base = 'http://127.0.0.1:18080/notes'
$lines = [Collections.Generic.List[string]]::new()
function Record([string]$line) { $lines.Add($line); Write-Host $line }
function Run-Step([string[]]$paramsList) {
    Record ("docker compose " + ($paramsList -join ' '))
    & docker compose @paramsList
    Check-Native
}
function Read-Back {
    Record "curl.exe -fsS $base"
    $body = curl.exe -fsS $base
    Check-Native
    Record "$body"
    if ("$body" -notmatch $id) { throw 'Missing original id' }
}
$previous = $env:COMPOSE_PROJECT_NAME
$port = $env:APP_PORT
Push-Location $clone
try {
    $env:COMPOSE_PROJECT_NAME = $project
    $env:APP_PORT = '18080'
    Record "1. Clean clone: git clone . ../$project"
    Record "COMPOSE_PROJECT_NAME=$project APP_PORT=18080"
    Run-Step @('up','-d','--build','--wait')
    Record 'docker compose ps'
    $status = docker compose ps
    Check-Native
    $status | ForEach-Object { Record $_ }
    Record "GET $base"
    $empty = curl.exe -fsS $base
    Check-Native
    Record "$empty"
    if ("$empty".Trim() -ne '[]') { throw 'Expected empty database' }
    Record ('POST ' + $base + ' {"text":"Demo"}')
    $note = Invoke-RestMethod $base -Method Post -ContentType application/json -Body '{"text":"Demo"}'
    $id = $note.id
    if (!$id) { throw 'Missing id' }
    Record ($note | ConvertTo-Json -Compress)
    Read-Back
    Record '2. Cache'
    Run-Step @('build','app')
    Add-Content app.py '# cache experiment' -Encoding ascii
    Record "Add-Content app.py '# cache experiment' -Encoding ascii"
    Record 'docker compose --progress=plain build app'
    $log = cmd.exe /d /c 'docker compose --progress=plain build app 2>&1'
    Check-Native
    $log | Where-Object { $_ -match 'pip install|COPY app.py|CACHED|DONE' } | ForEach-Object { Record $_ }
    Record '3. Persistence'
    Run-Step @('down')
    Record "docker volume ls --filter name=$project"
    docker volume ls --filter "name=$project" | ForEach-Object { Record $_ }
    Run-Step @('up','-d','--build','--wait')
    Read-Back
    Record '4. Outage'
    Run-Step @('stop','db')
    Record "curl.exe -i $base"
    $response = curl.exe -sS -i $base
    Check-Native
    $response | ForEach-Object { Record $_ }
    if ($response[0] -notmatch '503') { throw 'Expected HTTP 503' }
    Record 'docker compose logs --no-color --tail 8 app'
    docker compose logs --no-color --tail 8 app | ForEach-Object { Record $_ }
    Run-Step @('start','db')
    Run-Step @('up','-d','--wait','--no-build')
    Read-Back
    Run-Step @('down')
    $md = [IO.File]::ReadAllText($report).Split([string[]]@('<!-- RESULTS -->'),[StringSplitOptions]::None)[0]
    $block = @('<!-- RESULTS -->','## Experiment log','','~~~text') + $lines.ToArray() + @('~~~','')
    [IO.File]::WriteAllText($report, $md + ($block -join [Environment]::NewLine))
    Write-Host "Updated $report"
} finally {
    Pop-Location
    $env:COMPOSE_PROJECT_NAME = $previous
    $env:APP_PORT = $port
    Write-Host "Experiment clone: $clone"
}
