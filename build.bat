@echo off
setlocal

REM ============================================================
REM  FFmpeg 7.0 Windows Build Launcher
REM
REM  Compiler : w64devkit (MinGW-w64 GCC)
REM  Output   : FFmpeg.AutoGen (.NET) compatible DLLs
REM ============================================================

REM ===== USER SETTINGS - change these to match your environment =====

REM Path to w64devkit (extracted folder)
set W64DEVKIT_PATH=C:\w64devkit

REM Path to NASM installation
set "NASM_PATH=C:\Program Files\NASM"

REM ==================================================================

set BUILD_DIR=%~dp0
set BUILD_DIR=%BUILD_DIR:~0,-1%

REM Add w64devkit and NASM to PATH.
REM NASM path may contain spaces (e.g. "C:\Program Files\NASM").
REM Convert to 8.3 short form (e.g. "C:\PROGRA~1\NASM") via PowerShell.
REM Using $env:NASM_PATH prevents CMD from expanding %NASM_PATH% inside
REM backticks, which would cause a "space in path" parsing error.
for /f "usebackq delims=" %%i in (`powershell -nologo -noprofile -command "$fso=New-Object -ComObject Scripting.FileSystemObject; $fso.GetFolder($env:NASM_PATH).ShortPath"`) do set "NASM_PATH_S=%%i"
if not defined NASM_PATH_S set "NASM_PATH_S=%NASM_PATH%"
set "PATH=%W64DEVKIT_PATH%\bin;%NASM_PATH_S%;%PATH%"

REM Pass BUILD_DIR in forward-slash form to bash.
REM (w64devkit busybox bash does not resolve $0 to the script path)
set "FFMPEG_BUILD_ROOT=%BUILD_DIR:\=/%"

echo ============================================
echo   FFmpeg 7.0 Windows Build
echo   Compiler : w64devkit (MinGW-w64 GCC)
echo   Output   : %BUILD_DIR%\output\
echo ============================================
echo.

REM --- Check prerequisites ---
echo [Check] bash.exe ...
where bash.exe >nul 2>&1
if errorlevel 1 (
    echo.
    echo [ERROR] bash.exe not found.
    echo   Check W64DEVKIT_PATH: %W64DEVKIT_PATH%
    echo.
    pause
    exit /b 1
)
echo   OK

echo [Check] nasm.exe ...
where nasm.exe >nul 2>&1
if errorlevel 1 (
    echo.
    echo [ERROR] nasm.exe not found.
    echo   Check NASM_PATH: %NASM_PATH%
    echo   Resolved short path: %NASM_PATH_S%
    echo.
    pause
    exit /b 1
)
for /f "tokens=*" %%v in ('nasm --version 2^>^&1') do (
    echo   OK: %%v
    goto :nasm_done
)
:nasm_done

echo.
echo Starting build...
echo.

REM Run build.sh via bash
bash.exe "%BUILD_DIR%\build.sh"

if errorlevel 1 (
    echo.
    echo [ERROR] Build failed. Check the output above.
    pause
    exit /b 1
)

echo.
echo ============================================
echo   Build complete!
echo   DLL    : %BUILD_DIR%\output\bin\
echo   Headers: %BUILD_DIR%\output\include\
echo   Libs   : %BUILD_DIR%\output\lib\
echo ============================================
pause
