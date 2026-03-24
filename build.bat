@echo off
setlocal EnableDelayedExpansion

REM ============================================================
REM  FFmpeg 7.0 Windows Build - 起動スクリプト
REM
REM  コンパイラ : w64devkit (MinGW-w64 GCC)
REM  出力      : FFmpeg.AutoGen (.NET) 対応 DLL
REM ============================================================

REM ===== ユーザー設定 (環境に合わせて変更してください) =====

REM w64devkit の解凍先フォルダ
set W64DEVKIT_PATH=C:\w64devkit

REM NASM のインストールフォルダ
set NASM_PATH=C:\Program Files\NASM

REM =========================================================

set BUILD_DIR=%~dp0
set BUILD_DIR=%BUILD_DIR:~0,-1%

REM PATH に w64devkit と NASM を追加
set PATH=%W64DEVKIT_PATH%\bin;%NASM_PATH%;%PATH%

echo ============================================
echo   FFmpeg 7.0 Windows Build
echo   Compiler : w64devkit (MinGW-w64 GCC)
echo   出力     : %BUILD_DIR%\output\
echo ============================================
echo.

REM --- 前提チェック ---
echo [チェック] bash.exe ...
where bash.exe >nul 2>&1
if errorlevel 1 (
    echo.
    echo [エラー] bash.exe が見つかりません。
    echo   W64DEVKIT_PATH を確認してください: %W64DEVKIT_PATH%
    echo.
    pause
    exit /b 1
)
echo   OK

echo [チェック] nasm.exe ...
where nasm.exe >nul 2>&1
if errorlevel 1 (
    echo.
    echo [エラー] nasm.exe が見つかりません。
    echo   NASM_PATH を確認してください: %NASM_PATH%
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
echo ビルドを開始します...
echo.

REM build.sh を bash で実行
bash.exe "%BUILD_DIR%\build.sh"

if errorlevel 1 (
    echo.
    echo [エラー] ビルドに失敗しました。
    echo   build.sh のログを確認してください。
    pause
    exit /b 1
)

echo.
echo ============================================
echo   ビルド完了！
echo   DLL:              %BUILD_DIR%\output\bin\
echo   ヘッダー:         %BUILD_DIR%\output\include\
echo   インポートライブラリ: %BUILD_DIR%\output\lib\
echo ============================================
pause
