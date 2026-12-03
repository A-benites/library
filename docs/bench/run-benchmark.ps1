param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('baseline', 'after')]
    [string]$Stage,
    [Parameter(Mandatory = $true)]
    [string]$JMeterPath,
    [Parameter(Mandatory = $true)]
    [string]$ApacheBenchPath,
    [int[]]$Concurrency = @(1, 10, 50, 100)
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path '.').Path
$stageDir = Join-Path $repo "docs\bench\$Stage"
$toolsDir = Join-Path $env:TEMP 'stage4-tools'
$dist = Join-Path $toolsDir 'dist-stage4'
$sourceDist = Join-Path $repo 'build\install\library'
$serverScript = Join-Path $dist 'bin\library.bat'
$jmx = Join-Path $repo 'docs\bench\library.jmx'
$temporaryRuns = Join-Path $toolsDir $Stage

if (-not $env:JAVA_HOME -or -not (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    throw 'Set JAVA_HOME to the required JDK 21 before running the benchmark.'
}
if (-not (Test-Path $JMeterPath)) { throw "JMeter not found: $JMeterPath" }
if (-not (Test-Path $ApacheBenchPath)) { throw "Apache Bench not found: $ApacheBenchPath" }
if (-not (Test-Path (Join-Path $repo 'database-bench.db'))) {
    throw 'Run the seedBench task before the benchmark.'
}

New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
New-Item -ItemType Directory -Path $temporaryRuns -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $dist 'bin') -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $dist 'lib') -Force | Out-Null
Copy-Item -Path (Join-Path $sourceDist 'bin\*') -Destination (Join-Path $dist 'bin') -Recurse -Force
Copy-Item -Path (Join-Path $sourceDist 'lib\*') -Destination (Join-Path $dist 'lib') -Recurse -Force
if (-not (Test-Path (Join-Path $dist 'database-bench.db'))) {
    Copy-Item -LiteralPath (Join-Path $repo 'database-bench.db') -Destination (Join-Path $dist 'database-bench.db')
}

$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:DB_URL = 'jdbc:sqlite:database-bench.db'

function Stop-BenchmarkServer {
    $targets = Get-CimInstance Win32_Process | Where-Object {
        $_.CommandLine -and $_.CommandLine.Contains($dist) -and (
            ($_.Name -eq 'java.exe' -and $_.CommandLine -match 'cl\.ucn\.disc\.arqsist\.library\.App') -or
            ($_.Name -eq 'cmd.exe' -and $_.CommandLine -match 'library\.bat')
        )
    }
    foreach ($target in $targets) {
        Stop-Process -Id $target.ProcessId -Force -ErrorAction SilentlyContinue
    }
    for ($attempt = 0; $attempt -lt 40; $attempt++) {
        if (-not (Get-NetTCPConnection -State Listen -LocalPort 7070 -ErrorAction SilentlyContinue)) { return }
        Start-Sleep -Milliseconds 250
    }
    throw 'Port 7070 remains in use after stopping the benchmark server.'
}

function Start-BenchmarkServer([int]$threads) {
    Stop-BenchmarkServer
    $suffix = "c$threads"
    $out = Join-Path $temporaryRuns "server-$suffix.out.log"
    $err = Join-Path $temporaryRuns "server-$suffix.err.log"
    Start-Process -FilePath $serverScript -WorkingDirectory $dist -WindowStyle Hidden `
        -RedirectStandardOutput $out -RedirectStandardError $err | Out-Null

    $app = $null
    for ($attempt = 0; $attempt -lt 80; $attempt++) {
        $app = Get-CimInstance Win32_Process | Where-Object {
            $_.Name -eq 'java.exe' -and $_.CommandLine -and
            $_.CommandLine.Contains($dist) -and
            $_.CommandLine -match 'cl\.ucn\.disc\.arqsist\.library\.App'
        } | Select-Object -First 1
        if ($app -and (Get-NetTCPConnection -State Listen -LocalPort 7070 -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $app -or -not (Get-NetTCPConnection -State Listen -LocalPort 7070 -ErrorAction SilentlyContinue)) {
        Get-Content $out -ErrorAction SilentlyContinue
        Get-Content $err -ErrorAction SilentlyContinue
        Stop-BenchmarkServer
        throw "Fresh server failed to start at concurrency $threads."
    }
    if ($app.CommandLine -notmatch '-Xms512m' -or $app.CommandLine -notmatch '-Xmx512m') {
        Stop-BenchmarkServer
        throw 'The installDist process does not have the required fixed heap.'
    }
    Write-Output "Fresh server ready: concurrency=$threads PID=$($app.ProcessId), fixed heap verified."
}

function Invoke-AbRun([int]$threads, [int]$count, [string]$label, [string]$destination) {
    $runStamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $file = Join-Path $temporaryRuns "$label-$runStamp-attempt$attempt.txt"
        & $ApacheBenchPath -k -n $count -c $threads -H 'Accept-Encoding: gzip' 'http://localhost:7070/books' *> $file
        $exitCode = $LASTEXITCODE
        $raw = Get-Content $file -Raw
        $failed = [regex]::Match($raw, 'Failed requests:\s+(\d+)')
        $non2xx = [regex]::Match($raw, 'Non-2xx responses:\s+(\d+)')
        $failedCount = if ($failed.Success) { [int]$failed.Groups[1].Value } else { -1 }
        $non2xxCount = if ($non2xx.Success) { [int]$non2xx.Groups[1].Value } else { 0 }
        if ($exitCode -eq 0 -and $failed.Success -and $failedCount -eq 0 -and $non2xxCount -eq 0) {
            if ($destination) { Copy-Item -LiteralPath $file -Destination $destination }
            $summary = [regex]::Match($raw, 'Requests per second:.*').Value
            Write-Output "$label accepted: $summary"
            return
        }
        Write-Output "$label attempt $attempt rejected: exit=$exitCode failed=$failedCount non2xx=$non2xxCount"
    }
    throw "$label exceeded three Apache Bench attempts without a zero-error run."
}

function Invoke-JMeterRun([int]$threads, [string]$label, [string]$destinationStem) {
    $runStamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $attemptDir = Join-Path $temporaryRuns "$label-$runStamp-attempt$attempt"
        New-Item -ItemType Directory -Path $attemptDir | Out-Null
        $jtl = Join-Path $attemptDir "$label.jtl"
        $dashboard = Join-Path $attemptDir 'dashboard'
        $console = Join-Path $attemptDir 'console.txt'
        $log = Join-Path $attemptDir 'jmeter.log'
        & $JMeterPath -n -t $jmx "-Jthreads=$threads" -JresponseTimeout=120000 -Jramp=0 -Jduration=60 `
            -l $jtl -e -o $dashboard -j $log *> $console
        $exitCode = $LASTEXITCODE
        $raw = Get-Content $console -Raw
        $summaries = [regex]::Matches($raw, 'summary =.*')
        $summary = if ($summaries.Count -gt 0) { $summaries[$summaries.Count - 1] } else { [regex]::Match('', 'summary =.*') }
        $errors = [regex]::Match($summary.Value, 'Err:\s*(\d+)\s+\(([\d.]+)%\)')
        if ($exitCode -eq 0 -and $summary.Success -and $errors.Success -and [int]$errors.Groups[1].Value -eq 0) {
            if ($destinationStem) {
                $jtlDestination = Join-Path $stageDir "$destinationStem.jtl"
                $reportName = $destinationStem -replace '^results-', 'report-'
                $reportDestination = Join-Path $stageDir $reportName
                $logDestination = Join-Path $stageDir "$destinationStem-jmeter.txt"
                if ((Test-Path $jtlDestination) -or (Test-Path $reportDestination) -or (Test-Path $logDestination)) {
                    throw "Refusing to overwrite existing evidence: $destinationStem"
                }
                Copy-Item -LiteralPath $jtl -Destination $jtlDestination
                New-Item -ItemType Directory -Path $reportDestination | Out-Null
                Copy-Item -LiteralPath (Join-Path $dashboard 'statistics.json') `
                    -Destination (Join-Path $reportDestination 'statistics.json')
                Copy-Item -LiteralPath $console -Destination $logDestination
            }
            Write-Output "$label completed: $($summary.Value.Trim())"
            return
        }
        Write-Output "$label rejected: exit=$exitCode $($summary.Value.Trim()). Evidence: $attemptDir"
    }
    throw "$label failed to produce a zero-error JMeter run after three attempts."
}

$daemons = Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'GradleDaemon' }
if ($daemons) { throw 'Stop Gradle daemons before measurement.' }

try {
    Stop-BenchmarkServer
    foreach ($threads in $Concurrency) {
        Write-Output "=== $Stage concurrency $threads ==="
        Start-BenchmarkServer $threads
        Invoke-AbRun $threads 500 "ab-warmup-c$threads" ''
        Invoke-JMeterRun $threads "jmeter-warmup-c$threads" ''
        for ($run = 1; $run -le 3; $run++) {
            Invoke-JMeterRun $threads "${Stage}-c$threads-run$run" "results-c$threads-run$run"
        }
        for ($run = 1; $run -le 3; $run++) {
            $destination = Join-Path $stageDir "ab-books-c$threads-run$run.txt"
            if (Test-Path $destination) { throw "Refusing to overwrite existing evidence: $destination" }
            Invoke-AbRun $threads 2000 "ab-books-c$threads-run$run" $destination
        }
        Stop-BenchmarkServer
        Write-Output "=== completed $Stage concurrency $threads ==="
    }
} finally {
    Stop-BenchmarkServer
}
