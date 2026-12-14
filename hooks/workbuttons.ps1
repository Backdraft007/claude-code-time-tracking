# Claude Code hook for Workbuttons (Windows PowerShell 5.1 and PowerShell 7). https://workbuttons.de/claude-code
#   workbuttons.ps1 start   – UserPromptSubmit: start this session's project (or switch to it)
#   workbuttons.ps1 stop    – SessionEnd: stop, but only if this session's project is still running
#
# Project: first line of a .workbuttons file in the working directory or a parent directory;
#          otherwise the name of the repository folder (or the working directory). Unknown projects are never created.
# Configuration: environment variables WORKBUTTONS_API_KEY and optionally WORKBUTTONS_URL (default https://workbuttons.de),
#                the plugin option api_key, or the file %USERPROFILE%\.workbuttons.conf with these lines (KEY=VALUE).
#
# No output on stdout on success (it would end up in Claude's context). The hook never blocks Claude Code.

param([string]$Action)

[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Warn([string]$Text) { [Console]::Error.WriteLine("Workbuttons: $Text") }

if ($Action -ne 'start' -and $Action -ne 'stop') { Warn 'Usage: workbuttons.ps1 start|stop'; exit 0 }

$hookInput = $null
try { $hookInput = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { }

# Configuration: environment variables win, otherwise the file (read only, never executed)
$url = $env:WORKBUTTONS_URL
$apiKey = $env:WORKBUTTONS_API_KEY
if (-not $apiKey) { $apiKey = $env:CLAUDE_PLUGIN_OPTION_API_KEY }
$conf = Join-Path $HOME '.workbuttons.conf'
if (Test-Path $conf) {
    foreach ($line in Get-Content $conf) {
        if ($line -match '^\s*(WORKBUTTONS_URL|WORKBUTTONS_API_KEY)\s*=\s*"?([^"]*)"?\s*$') {
            if ($Matches[1] -eq 'WORKBUTTONS_URL' -and -not $url) { $url = $Matches[2] }
            if ($Matches[1] -eq 'WORKBUTTONS_API_KEY' -and -not $apiKey) { $apiKey = $Matches[2] }
        }
    }
}
if (-not $url) { $url = 'https://workbuttons.de' }
if (-not $apiKey) { Warn 'API key missing. Plugin: run /plugin configure workbuttons@workbuttons. Otherwise set WORKBUTTONS_API_KEY (environment or .workbuttons.conf).'; exit 0 }

$cwd = if ($hookInput -and $hookInput.cwd) { $hookInput.cwd } else { (Get-Location).Path }
$session = if ($hookInput -and $hookInput.session_id) { $hookInput.session_id } else { 'unknown' }

function Get-ProjectName([string]$Start) {
    $dir = $Start
    $repo = $null
    while ($dir) {
        $file = Join-Path $dir '.workbuttons'
        if (Test-Path -LiteralPath $file -PathType Leaf) {
            return ((Get-Content -LiteralPath $file -TotalCount 1 -Encoding UTF8) -as [string]).Trim()
        }
        if (-not $repo -and (Test-Path -LiteralPath (Join-Path $dir '.git'))) { $repo = $dir }
        $parent = Split-Path -Parent $dir
        if (-not $parent -or $parent -eq $dir) { break }
        $dir = $parent
    }
    if ($repo) { return Split-Path -Leaf $repo }
    return Split-Path -Leaf $Start
}
$project = Get-ProjectName $cwd
if (-not $project) { exit 0 }

$body = 'action=' + [Uri]::EscapeDataString($Action) + '&project=' + [Uri]::EscapeDataString($project)
$code = 0
$responseBody = ''
try {
    Invoke-WebRequest -UseBasicParsing -Method Post -Uri ($url.TrimEnd('/') + '/api.php') `
        -Headers @{ 'X-API-Key' = $apiKey } -ContentType 'application/x-www-form-urlencoded' `
        -Body $body -TimeoutSec 5 | Out-Null
    exit 0
} catch {
    if ($_.Exception.Response) {
        $code = [int]$_.Exception.Response.StatusCode
        if ($_.ErrorDetails -and $_.ErrorDetails.Message) {
            $responseBody = $_.ErrorDetails.Message
        } else {
            # Windows PowerShell 5.1 leaves ErrorDetails empty: read the body from the response stream
            try {
                $reader = New-Object IO.StreamReader($_.Exception.Response.GetResponseStream(), [Text.Encoding]::UTF8)
                $responseBody = $reader.ReadToEnd()
                $reader.Close()
            } catch { }
        }
    } else {
        Warn ('Server not reachable: ' + $_.Exception.Message)
        exit 0
    }
}

$message = "HTTP $code"
try { $parsed = $responseBody | ConvertFrom-Json; if ($parsed.error) { $message = $parsed.error } } catch { }

if ($Action -eq 'start') {
    # Notify the user once per session, not on every prompt
    $mark = Join-Path ([IO.Path]::GetTempPath()) ("workbuttons-$session.warned")
    if (-not (Test-Path -LiteralPath $mark)) {
        New-Item -ItemType File -Path $mark -Force | Out-Null
        @{ systemMessage = "Workbuttons: $message No time tracking for this session." } | ConvertTo-Json -Compress
    }
} else {
    Warn $message
}
exit 0
