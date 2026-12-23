[CmdletBinding()]
param(
    [ValidateSet('apk', 'appbundle', 'web', 'windows', 'all')]
    [string]$Target = 'apk',

    [ValidateSet('release', 'debug', 'profile')]
    [string]$Mode = 'release',

    [switch]$SplitPerAbi,
    [switch]$SkipAnalyze,
    [switch]$SkipTests,
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

function Resolve-FlutterExe {
    $cmd = Get-Command flutter -ErrorAction SilentlyContinue
    if ($cmd) {
        return $cmd.Source
    }

    $localProps = Join-Path $ProjectRoot 'android\local.properties'
    if (Test-Path $localProps) {
        $line = Get-Content $localProps | Where-Object { $_ -match '^flutter\.sdk=' } | Select-Object -First 1
        if ($line) {
            $rawPath = $line.Substring('flutter.sdk='.Length).Trim()
            # Unescape Java properties path escaping (\\ -> \, \: -> :)
            $sdkPath = $rawPath.Replace('\\', '\').Replace('\:', ':')
            $candidate = Join-Path $sdkPath 'bin\flutter.bat'
            if (Test-Path $candidate) {
                return $candidate
            }
        }
    }

    throw "Flutter executable not found. Add Flutter 'bin' directory to PATH or set flutter.sdk in android\local.properties."
}

function Invoke-Flutter {
    param([string[]]$FlutterArgs)
    Write-Host ""
    Write-Host ">>> flutter $($FlutterArgs -join ' ')" -ForegroundColor Cyan
    & $script:FlutterExe @FlutterArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter command failed with exit code $LASTEXITCODE."
    }
}

function Show-Artifact {
    param(
        [string]$Label,
        [string]$Path
    )
    if (Test-Path $Path) {
        $item = Get-Item $Path
        if ($item.PSIsContainer) {
            Write-Host "  [OK] $Label -> $($item.FullName)" -ForegroundColor Green
        } else {
            $sizeMb = [math]::Round($item.Length / 1MB, 2)
            Write-Host "  [OK] $Label -> $($item.FullName) ($sizeMb MB)" -ForegroundColor Green
        }
    } else {
        Write-Host "  [?] Expected output not found at $Path" -ForegroundColor Yellow
    }
}

function Build-Target {
    param([string]$Name)

    switch ($Name) {
        'apk' {
            $buildArgs = @('build', 'apk', "--$Mode")
            if ($SplitPerAbi -and $Mode -eq 'release') {
                $buildArgs += '--split-per-abi'
            }
            Invoke-Flutter -FlutterArgs $buildArgs
            Write-Host "`nBuild output:" -ForegroundColor Green
            $apkDir = Join-Path $ProjectRoot 'build\app\outputs\flutter-apk'
            if ($SplitPerAbi -and $Mode -eq 'release') {
                Get-ChildItem -Path $apkDir -Filter "app-*-$Mode.apk" -ErrorAction SilentlyContinue | ForEach-Object {
                    Show-Artifact -Label $_.Name -Path $_.FullName
                }
            } else {
                Show-Artifact -Label "Android APK ($Mode)" -Path (Join-Path $apkDir "app-$Mode.apk")
            }
        }
        'appbundle' {
            Invoke-Flutter -FlutterArgs @('build', 'appbundle', "--$Mode")
            Write-Host "`nBuild output:" -ForegroundColor Green
            Show-Artifact -Label "Android App Bundle ($Mode)" -Path (Join-Path $ProjectRoot "build\app\outputs\bundle\$Mode\app-$Mode.aab")
        }
        'web' {
            Invoke-Flutter -FlutterArgs @('build', 'web', "--$Mode")
            Write-Host "`nBuild output:" -ForegroundColor Green
            Show-Artifact -Label "Web ($Mode)" -Path (Join-Path $ProjectRoot 'build\web')
        }
        'windows' {
            Write-Host "Note: Windows desktop builds with plugins require Developer Mode enabled (start ms-settings:developers)." -ForegroundColor Yellow
            Invoke-Flutter -FlutterArgs @('build', 'windows', "--$Mode")
            $modeCap = $Mode.Substring(0, 1).ToUpper() + $Mode.Substring(1)
            Write-Host "`nBuild output:" -ForegroundColor Green
            Show-Artifact -Label "Windows ($Mode)" -Path (Join-Path $ProjectRoot "build\windows\x64\runner\$modeCap")
        }
    }
}

$script:FlutterExe = Resolve-FlutterExe
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

Write-Host "========================================" -ForegroundColor DarkCyan
Write-Host "  Lain Dain Flutter Build Script" -ForegroundColor White
Write-Host "  Target : $Target" -ForegroundColor Gray
Write-Host "  Mode   : $Mode" -ForegroundColor Gray
Write-Host "  Flutter: $script:FlutterExe" -ForegroundColor Gray
Write-Host "========================================" -ForegroundColor DarkCyan

if ($Clean) {
    Invoke-Flutter -FlutterArgs @('clean')
}

Invoke-Flutter -FlutterArgs @('pub', 'get')

if (-not $SkipAnalyze) {
    Invoke-Flutter -FlutterArgs @('analyze')
}

if (-not $SkipTests) {
    Invoke-Flutter -FlutterArgs @('test')
}

if ($Target -eq 'all') {
    Build-Target -Name 'apk'
    Build-Target -Name 'appbundle'
    Build-Target -Name 'web'
} else {
    Build-Target -Name $Target
}

$stopwatch.Stop()
$elapsed = [math]::Round($stopwatch.Elapsed.TotalSeconds, 1)
Write-Host ""
Write-Host "Build completed successfully in $elapsed seconds." -ForegroundColor Green
