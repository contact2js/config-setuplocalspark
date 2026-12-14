<#
.SYNOPSIS
  Switch the active Spark version by pointing SPARK_HOME (and PATH) at a subfolder of C:\Data\spark.

.EXAMPLE
  .\Set-Spark.ps1                       # lists available versions and the current one
  .\Set-Spark.ps1 spark-3.5.1-bin-hadoop3
  .\Set-Spark.ps1 3.5                   # partial name works if it matches exactly one folder
  .\Set-Spark.ps1 3.5.1 -Machine        # system-wide (run PowerShell as Administrator)
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Version,

    [string]$Root = 'C:\Data\spark',

    # Write to system environment instead of the current user's (needs admin)
    [switch]$Machine
)

$ErrorActionPreference = 'Stop'
$scope = if ($Machine) { 'Machine' } else { 'User' }

if (-not (Test-Path $Root)) { throw "Spark root not found: $Root" }

$folders = Get-ChildItem -Path $Root -Directory | Sort-Object Name
$current = [Environment]::GetEnvironmentVariable('SPARK_HOME', $scope)

# No argument: list versions
if (-not $Version) {
    Write-Host "Available Spark versions in $Root ($scope scope):`n"
    foreach ($f in $folders) {
        $mark = if ($current -and ($f.FullName -ieq $current.TrimEnd('\'))) { '*' } else { ' ' }
        Write-Host " $mark $($f.Name)"
    }
    Write-Host "`nCurrent SPARK_HOME: $(if ($current) { $current } else { '(not set)' })"
    return
}

# Resolve folder: exact match first, then unique partial match
$match = $folders | Where-Object { $_.Name -ieq $Version }
if (-not $match) { $match = @($folders | Where-Object { $_.Name -like "*$Version*" }) }
if ($match.Count -eq 0) { throw "No Spark folder matching '$Version' under $Root" }
if ($match.Count -gt 1) {
    throw "'$Version' is ambiguous. Matches:`n  $($match.Name -join "`n  ")"
}
$target = $match[0].FullName

if (-not (Test-Path (Join-Path $target 'bin'))) {
    throw "$target has no 'bin' folder - is it a valid Spark distribution?"
}

# --- Update PATH in the registry (preserves unexpanded %VARS% and REG_EXPAND_SZ) ---
$regPath = if ($Machine) {
    'SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
} else {
    'Environment'
}
$hive = if ($Machine) { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
$key  = $hive.OpenSubKey($regPath, $true)
try {
    $rawPath = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $entries = $rawPath -split ';' | Where-Object { $_ -ne '' }

    # Drop any hard-coded Spark bin entries under the root, and any existing %SPARK_HOME%\bin
    $rootEsc = [regex]::Escape($Root.TrimEnd('\'))
    $clean = $entries | Where-Object {
        $_ -notmatch "^$rootEsc\\[^\\]+\\bin\\?$" -and $_ -ine '%SPARK_HOME%\bin'
    }
    $newPath = (@($clean) + '%SPARK_HOME%\bin') -join ';'
    $key.SetValue('Path', $newPath, [Microsoft.Win32.RegistryValueKind]::ExpandString)
}
finally { $key.Close() }

# Setting a variable via .NET also broadcasts WM_SETTINGCHANGE so new processes pick up changes
[Environment]::SetEnvironmentVariable('SPARK_HOME', $target, $scope)

# --- Update the current PowerShell session too ---
$env:SPARK_HOME = $target
$sessionPath = ($env:Path -split ';' | Where-Object {
    $_ -ne '' -and $_ -notmatch "^$rootEsc\\[^\\]+\\bin\\?$"
}) + (Join-Path $target 'bin')
$env:Path = $sessionPath -join ';'

Write-Host "SPARK_HOME ($scope) -> $target" -ForegroundColor Green
Write-Host "Open a NEW terminal for other windows/apps to see the change." -ForegroundColor Yellow

# Warn if the other scope also defines SPARK_HOME (it can shadow/confuse)
$otherScope = if ($Machine) { 'User' } else { 'Machine' }
$other = [Environment]::GetEnvironmentVariable('SPARK_HOME', $otherScope)
if ($other) { Write-Warning "SPARK_HOME is also set at $otherScope scope ($other). User scope overrides Machine scope for your sessions." }

if (Get-Command spark-submit.cmd -ErrorAction SilentlyContinue) {
    & spark-submit.cmd --version 2>&1 | Select-String -Pattern 'version' | Select-Object -First 1
}
