param([switch]$SetKey)

$ErrorActionPreference = 'Stop'
$keyFile = Join-Path $PSScriptRoot '../.autocell-local/openrouter-key.dpapi'
if ($SetKey) {
    $parent = Split-Path -Parent $keyFile
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    $replacement = Read-Host 'OpenRouter API key' -AsSecureString
    if ($replacement.Length -eq 0) { throw 'Enter an OpenRouter API key.' }
    ConvertFrom-SecureString $replacement | Set-Content -LiteralPath $keyFile -NoNewline
}

$priorKey = [Environment]::GetEnvironmentVariable('OPENROUTER_API_KEY', 'Process')
try {
    if (-not $priorKey -or $SetKey) {
        if (-not (Test-Path -LiteralPath $keyFile)) {
            throw 'Run this script with -SetKey to save the OpenRouter credential for this Windows account.'
        }
        $secret = ConvertTo-SecureString (Get-Content -LiteralPath $keyFile -Raw)
        $env:OPENROUTER_API_KEY = [System.Net.NetworkCredential]::new('', $secret).Password
    }
    & node (Join-Path $PSScriptRoot 'auto-cell-ai-local.mjs')
    if ($LASTEXITCODE -ne 0) { throw "Auto Cell AI server exited with code $LASTEXITCODE." }
} finally {
    [Environment]::SetEnvironmentVariable('OPENROUTER_API_KEY', $priorKey, 'Process')
}
