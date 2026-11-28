[CmdletBinding()]
param(
    [ValidateSet('all', 'clean', 'hap', 'app')]
    [string]$Task = 'all'
)

$ErrorActionPreference = 'Stop'

$RepoRoot = $PSScriptRoot
$ToolsRoot = Join-Path (Split-Path -Parent $RepoRoot) 'tools'
$CliRoot = Join-Path $ToolsRoot 'harmonyos-cli\5.1.0.849-windows-x64\command-line-tools'
$JdkRoot = Get-ChildItem -LiteralPath $ToolsRoot -Filter 'jdk-17*' -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending |
    Select-Object -First 1
$LogRoot = Join-Path (Split-Path -Parent $RepoRoot) 'preview\local-build\logs'
$HvigorUserHome = Join-Path $ToolsRoot 'cache\hvigor'

if (-not $JdkRoot) {
    throw "JDK 17 was not found under $ToolsRoot."
}
foreach ($path in @(
    "$CliRoot\bin\hvigorw.bat",
    "$CliRoot\bin\ohpm.bat",
    "$CliRoot\tool\node\node.exe",
    "$CliRoot\sdk\default\openharmony"
)) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "HarmonyOS toolchain path is missing: $path"
    }
}

if (Test-Path -LiteralPath "$($JdkRoot.FullName)\bin\java.exe") {
    $JdkHome = $JdkRoot
}
else {
    $JdkHome = Get-ChildItem -LiteralPath $JdkRoot.FullName -Filter 'jdk-17*' -Directory -ErrorAction SilentlyContinue |
        Select-Object -First 1
}
if (-not $JdkHome -or -not (Test-Path -LiteralPath "$($JdkHome.FullName)\bin\java.exe")) {
    throw "JDK 17 binaries were not found under $($JdkRoot.FullName)."
}

$env:JAVA_HOME = $JdkHome.FullName
$env:DEVECO_SDK_HOME = "$CliRoot\sdk"
$env:DEVECO_NODE_HOME = "$CliRoot\tool\node"
$env:HVIGOR_USER_HOME = $HvigorUserHome
$env:PATH = "$env:JAVA_HOME\bin;$env:DEVECO_NODE_HOME;$CliRoot\bin;$env:PATH"

New-Item -ItemType Directory -Path $LogRoot -Force | Out-Null
New-Item -ItemType Directory -Path $HvigorUserHome -Force | Out-Null
Start-Transcript -Path (Join-Path $LogRoot 'build-local.log') -Force | Out-Null

function Invoke-Tool {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string[]]$ToolArgs,
        [string]$WorkingDirectory = $RepoRoot
    )

    $quotedArgs = ($ToolArgs | ForEach-Object { '"' + $_ + '"' }) -join ' '
    Write-Host "Command: `"$FilePath`" $quotedArgs"
    Write-Host "WorkingDirectory: $WorkingDirectory"
    Push-Location -LiteralPath $WorkingDirectory
    try {
        & $FilePath @ToolArgs
        $exitCode = $LASTEXITCODE
    }
    finally {
        Pop-Location
    }
    Write-Host "Exit code: $exitCode"
    if ($exitCode -ne 0) {
        throw "Command failed with exit code ${exitCode}: $FilePath $quotedArgs"
    }
}

try {
    Write-Host "JDK: $env:JAVA_HOME"
    Write-Host "DEVECO_SDK_HOME: $env:DEVECO_SDK_HOME"
    Write-Host "DEVECO_NODE_HOME: $env:DEVECO_NODE_HOME"
    Write-Host "HVIGOR_USER_HOME: $env:HVIGOR_USER_HOME"
    Invoke-Tool (Join-Path $env:JAVA_HOME 'bin\java.exe') @('-version')
    Invoke-Tool (Join-Path $env:DEVECO_NODE_HOME 'node.exe') @('--version')
    Invoke-Tool (Join-Path $env:DEVECO_NODE_HOME 'npm.cmd') @('--version')
    Invoke-Tool (Join-Path $CliRoot 'bin\hvigorw.bat') @('-v')
    Invoke-Tool (Join-Path $CliRoot 'bin\ohpm.bat') @('-v')
    Invoke-Tool (Join-Path $CliRoot 'bin\ohpm.bat') @('install', '--all')
    Invoke-Tool (Join-Path $CliRoot 'bin\ohpm.bat') @('install', '--all') (Join-Path $RepoRoot 'entry')

    $hvigor = Join-Path $CliRoot 'bin\hvigorw.bat'
    if ($Task -in @('all', 'clean')) {
        Invoke-Tool $hvigor @('clean', '--no-daemon')
    }
    if ($Task -in @('all', 'hap')) {
        Invoke-Tool $hvigor @('assembleHap', '--mode', 'module', '-p', 'product=default', '-p', 'buildMode=debug', '--no-daemon')
    }
    if ($Task -in @('all', 'app')) {
        Invoke-Tool $hvigor @('assembleApp', '--mode', 'project', '-p', 'product=default', '-p', 'buildMode=debug', '--no-daemon')
    }
}
finally {
    Stop-Transcript | Out-Null
}
