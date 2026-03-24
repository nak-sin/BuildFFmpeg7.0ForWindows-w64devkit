# FFmpeg 7.0 Windows Build (w64devkit + NASM)

FFmpeg 7.0 を Windows 上で DLL としてビルドするスクリプト一式です。
C# アプリから **FFmpeg.AutoGen** 経由でリンクすることを前提としています。

---

## 概要

| 項目 | 内容 |
|------|------|
| FFmpeg バージョン | 7.0 |
| ライセンス | LGPL 2.1 or later |
| コンパイラ | w64devkit (MinGW-w64 GCC) |
| ターゲット | Windows x64 |
| HW アクセラレーション | NVIDIA NVENC/NVDEC、AMD AMF、D3D11VA、DXVA2 |

---

## 事前準備

### 必須ツール

#### 1. w64devkit
MinGW-w64 GCC のスタンドアロン環境。インストール不要、解凍するだけで使用可能。

- 入手先: https://github.com/skeeto/w64devkit/releases
- ファイル: `w64devkit-x64-*.zip`
- 解凍先: `C:\w64devkit`（変更可）

#### 2. NASM
x86/x64 アセンブラ。FFmpeg の最適化コードのビルドに必要。

- 入手先: https://www.nasm.us/pub/nasm/releasebuilds/
- ファイル: `nasm-*-installer-x64.exe`
- インストール先: `C:\Program Files\NASM`（変更可）

> **Note:** MSYS2 や Visual Studio のインストールは不要です。

---

## 使い方

### 1. パス設定の確認

[build.bat](build.bat) の先頭にある2つの変数を環境に合わせて変更します。

```bat
set W64DEVKIT_PATH=C:\w64devkit        ← w64devkit の解凍先
set NASM_PATH=C:\Program Files\NASM    ← NASM のインストール先
```

### 2. ビルド実行

```
build.bat をダブルクリック
```

以下が自動的に実行されます：

| ステップ | 処理内容 |
|---------|---------|
| [1/6] | FFmpeg 7.0 ソースをダウンロード・展開 |
| [2/6] | NVIDIA nv-codec-headers をダウンロード・配置 |
| [3/6] | AMD AMF SDK ヘッダーをダウンロード・配置 |
| [4/6] | FFmpeg を configure（HW アクセラレーション有効） |
| [5/6] | make でビルド（CPU コア数に応じた並列ビルド） |
| [6/6] | make install で output フォルダに出力 |

---

## 出力ファイル

ビルド成功後、以下のフォルダに出力されます。

```
output/
├── bin/                  ← DLL（C# アプリと同じフォルダに配置）
│   ├── avcodec-61.dll
│   ├── avdevice-61.dll
│   ├── avfilter-10.dll
│   ├── avformat-61.dll
│   ├── avutil-59.dll
│   ├── swresample-5.dll
│   └── swscale-8.dll
├── include/              ← C/C++ ヘッダーファイル
│   ├── libavcodec/
│   ├── libavformat/
│   └── ...
└── lib/                  ← インポートライブラリ (.lib) と pkgconfig
    ├── libavcodec.dll.a
    └── ...
```

---

## HW アクセラレーション

### 対応機能

| 機能 | ベンダー | 種別 | 実行時要件 |
|------|---------|------|-----------|
| NVENC | NVIDIA | エンコード | NVIDIA GPU + ドライバ |
| NVDEC | NVIDIA | デコード (hwaccel) | NVIDIA GPU + ドライバ |
| CUVID | NVIDIA | デコード (demux) | NVIDIA GPU + ドライバ |
| AMF | AMD | エンコード/デコード | AMD GPU + ドライバ |
| D3D11VA | Intel/AMD/NVIDIA | デコード | Windows + GPU ドライバ |
| DXVA2 | Intel/AMD/NVIDIA | デコード (legacy) | Windows + GPU ドライバ |

> **重要:** DLL 自体に SDK は含まれません。ビルド時にヘッダーのみ使用します。
> 実行時は GPU ドライバのみが必要です（CUDA Toolkit 等の追加インストール不要）。

### ビルド時に自動ダウンロードされる SDK

| SDK | バージョン | ライセンス | 用途 |
|-----|-----------|-----------|------|
| [nv-codec-headers](https://github.com/FFmpeg/nv-codec-headers) | n12.2.72.0 | MIT | NVIDIA NVENC/NVDEC |
| [AMF SDK](https://github.com/GPUOpen-LibrariesAndSDKs/AMF) | 1.4.35 | MIT | AMD AMF |

---

## FFmpeg.AutoGen での使用方法

### NuGet パッケージ

```
FFmpeg.AutoGen
```

### DLL の配置

`output\bin\` 内の `.dll` ファイルを C# プロジェクトの出力フォルダに配置します。

```
MyApp.exe
avcodec-61.dll
avformat-61.dll
avutil-59.dll
swresample-5.dll
swscale-8.dll
avfilter-10.dll
avdevice-61.dll
```

### コード例

```csharp
// NVIDIA H.264 ハードウェアエンコード
var encoder = ffmpeg.avcodec_find_encoder_by_name("h264_nvenc");

// NVIDIA H.265 ハードウェアエンコード
var encoder = ffmpeg.avcodec_find_encoder_by_name("hevc_nvenc");

// AMD H.264 ハードウェアエンコード
var encoder = ffmpeg.avcodec_find_encoder_by_name("h264_amf");

// AMD H.265 ハードウェアエンコード
var encoder = ffmpeg.avcodec_find_encoder_by_name("hevc_amf");

// D3D11VA ハードウェアデコード (Intel/AMD/NVIDIA 共通)
AVBufferRef* hwDeviceCtx = null;
ffmpeg.av_hwdevice_ctx_create(
    &hwDeviceCtx,
    AVHWDeviceType.AV_HWDEVICE_TYPE_D3D11VA,
    null, null, 0);
```

---

## ファイル構成

```
BuildFFmpeg7.0/
├── build.bat             ← メインスクリプト（ダブルクリックで実行）
├── build.sh              ← ビルドロジック（build.bat から呼び出し）
├── README.md             ← このファイル
│
├── ffmpeg-7.0.tar.bz2    ← 自動ダウンロード（FFmpeg ソース）
├── ffmpeg-7.0/           ← 自動展開（FFmpeg ソースツリー）
│
├── nv-codec-headers-*/   ← 自動ダウンロード（NVIDIA ヘッダー）
├── AMF-*/                ← 自動ダウンロード（AMD ヘッダー）
├── deps/                 ← ビルド用ヘッダー・pkgconfig の配置先
│
└── output/               ← ビルド成果物（DLL、ヘッダー、lib）
```

---

## トラブルシューティング

### `bash.exe が見つかりません`
`build.bat` の `W64DEVKIT_PATH` が正しいか確認してください。
`bash.exe` は `<W64DEVKIT_PATH>\bin\bash.exe` に存在する必要があります。

### `nasm.exe が見つかりません`
`build.bat` の `NASM_PATH` が正しいか確認してください。
NASM インストーラ実行後、`C:\Program Files\NASM\nasm.exe` が存在するか確認してください。

### configure エラー: `cuda requested, but not all dependencies are satisfied`
`deps/include/ffnvcodec/` フォルダが空になっている可能性があります。
フォルダを削除してから再実行してください。

```bat
rmdir /s /q deps
build.bat
```

### ビルドが途中で失敗する
`ffmpeg-7.0/` と `output/` を削除して再ビルドしてください（ソースアーカイブは再利用されます）。

```bat
rmdir /s /q ffmpeg-7.0
rmdir /s /q output
build.bat
```

---

## ライセンスについて

このビルドは **LGPL 2.1 or later** です。
configure オプションで `--disable-gpl` `--disable-nonfree` を明示的に指定しています。

LGPL ライブラリとして配布・利用する際の主な要件：

- FFmpeg の DLL はダイナミックリンク（P/Invoke）で使用すること ✅（FFmpeg.AutoGen はこの方式）
- エンドユーザーが FFmpeg の DLL を差し替えられる構成にすること
- FFmpeg のソースコードをアプリに静的リンクしないこと

詳細は [FFmpeg ライセンスポリシー](https://ffmpeg.org/legal.html) を参照してください。
