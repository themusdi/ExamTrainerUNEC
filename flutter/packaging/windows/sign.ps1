param(
    [Parameter(Mandatory = $true)]
    [string]$Path
)

$ErrorActionPreference = 'Stop'

$certPath = $env:WINDOWS_CERTIFICATE_PATH
$certPassword = $env:WINDOWS_CERTIFICATE_PASSWORD
if (-not $certPath -or -not (Test-Path -LiteralPath $certPath)) {
    throw 'WINDOWS_CERTIFICATE_PATH is missing or does not exist.'
}
if (-not $certPassword) {
    throw 'WINDOWS_CERTIFICATE_PASSWORD is not set.'
}
if (-not (Test-Path -LiteralPath $Path)) {
    throw "File to sign was not found: $Path"
}

$signtool = $null
$cmd = Get-Command signtool.exe -ErrorAction SilentlyContinue
if ($cmd) {
    $signtool = $cmd.Source
}
if (-not $signtool) {
    $kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
    if (Test-Path $kits) {
        $signtool = Get-ChildItem $kits -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match '\\x64\\' } |
            Sort-Object FullName -Descending |
            Select-Object -First 1 -ExpandProperty FullName
    }
}
if (-not $signtool) {
    throw 'signtool.exe was not found. Install the Windows SDK signing tools.'
}

$timestamp = if ($env:WINDOWS_TIMESTAMP_URL) {
    $env:WINDOWS_TIMESTAMP_URL
} else {
    'http://timestamp.digicert.com'
}

& $signtool sign /fd SHA256 /tr $timestamp /td SHA256 /f $certPath /p $certPassword $Path
if ($LASTEXITCODE -ne 0) {
    throw "signtool failed with exit code $LASTEXITCODE for $Path"
}
Write-Host "Authenticode-signed: $Path"
