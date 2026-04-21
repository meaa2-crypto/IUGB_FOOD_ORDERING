param(
  [string]$DbHost = $env:DB_HOST,
  [string]$DbPort = $env:DB_PORT,
  [string]$DbUser = $env:DB_USER,
  [string]$DbPassword = $env:DB_PASSWORD,
  [string]$DbName = $env:DB_NAME,
  [string]$OutputDir = "$(Join-Path $PSScriptRoot 'backups')"
)

if ([string]::IsNullOrWhiteSpace($DbHost)) { throw "DB_HOST is required" }
if ([string]::IsNullOrWhiteSpace($DbPort)) { $DbPort = '3306' }
if ([string]::IsNullOrWhiteSpace($DbUser)) { throw "DB_USER is required" }
if ([string]::IsNullOrWhiteSpace($DbName)) { throw "DB_NAME is required" }

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

$ts = Get-Date -Format "yyyyMMdd-HHmmss"
$outFile = Join-Path $OutputDir ("{0}-{1}.sql" -f $DbName, $ts)

$env:MYSQL_PWD = $DbPassword

Write-Host "Backing up $DbName to $outFile" -ForegroundColor Cyan

& mysqldump --host=$DbHost --port=$DbPort --user=$DbUser --routines --triggers --single-transaction --databases $DbName > $outFile

if ($LASTEXITCODE -ne 0) {
  throw "mysqldump failed with exit code $LASTEXITCODE"
}

Write-Host "Backup OK: $outFile" -ForegroundColor Green
