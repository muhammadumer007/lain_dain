@echo off
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1" -Target apk -Mode release %*
set "EXITCODE=%ERRORLEVEL%"
echo.
if %EXITCODE% equ 0 (
    echo APK build finished successfully!
) else (
    echo Build failed with exit code %EXITCODE%.
)
pause
exit /b %EXITCODE%
