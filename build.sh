#!/bin/bash
set -euo pipefail

# ============================================================
#  FFmpeg 7.0 Windows Build Script
#  実行環境 : w64devkit (MinGW-w64 GCC) + NASM
#  ライセンス: LGPL 2.1 or later
#  HW Accel  : NVIDIA NVENC/NVDEC, AMD AMF, D3D11VA (Intel/AMD/NVIDIA)
# ============================================================

FFMPEG_VERSION="7.0"
FFMPEG_ARCHIVE="ffmpeg-${FFMPEG_VERSION}.tar.bz2"
FFMPEG_URL="https://ffmpeg.org/releases/${FFMPEG_ARCHIVE}"
FFMPEG_SRC_DIR="ffmpeg-${FFMPEG_VERSION}"

# NVIDIA nv-codec-headers (ヘッダーのみ、ランタイム不要)
NV_CODEC_TAG="n12.2.72.0"
NV_HEADERS_ARCHIVE="nv-codec-headers-${NV_CODEC_TAG}.tar.gz"
NV_HEADERS_URL="https://github.com/FFmpeg/nv-codec-headers/archive/refs/tags/${NV_CODEC_TAG}.tar.gz"
NV_HEADERS_SRC_DIR="nv-codec-headers-${NV_CODEC_TAG}"

# AMD AMF headers (ヘッダーのみ、ランタイム不要)
AMF_VERSION="1.4.35"
AMF_ARCHIVE="AMF-${AMF_VERSION}.tar.gz"
AMF_URL="https://github.com/GPUOpen-LibrariesAndSDKs/AMF/archive/refs/tags/v${AMF_VERSION}.tar.gz"
AMF_SRC_DIR="AMF-${AMF_VERSION}"

# BUILD_ROOT を決定する
# build.bat から呼び出された場合は FFMPEG_BUILD_ROOT 環境変数を使用する
# (w64devkit の busybox bash では $0 が bash 自身のパスになるため)
# 直接 bash で実行する場合は $0 から取得する
if [ -n "${FFMPEG_BUILD_ROOT:-}" ]; then
    BUILD_ROOT="${FFMPEG_BUILD_ROOT}"
else
    BUILD_ROOT="$(cd "$(dirname "$0")" && pwd)"
fi
DEPS_DIR="${BUILD_ROOT}/deps"
OUTPUT_DIR="${BUILD_ROOT}/output"

# FFmpeg の configure はスペースを含むパスに対応していない
case "${BUILD_ROOT}" in
    *" "*)
        echo "[ERROR] ビルドフォルダのパスにスペースが含まれています: ${BUILD_ROOT}"
        echo "        スペースを含まないパスにフォルダを移動してください。"
        exit 1
        ;;
esac

echo "============================================"
echo "  FFmpeg ${FFMPEG_VERSION} Windows Build"
echo "  License  : LGPL 2.1 or later"
echo "  HW Accel : NVIDIA NVENC/NVDEC, AMD AMF, D3D11VA/DXVA2"
echo "  OUTPUT   : ${OUTPUT_DIR}"
echo "============================================"
echo ""

mkdir -p "${DEPS_DIR}/include" "${DEPS_DIR}/lib/pkgconfig"

# ============================================================
# [1/6] FFmpeg ソース
# ============================================================
echo "[1/6] FFmpeg ソースを確認中..."
cd "${BUILD_ROOT}"

if [ ! -f "${FFMPEG_ARCHIVE}" ]; then
    echo "  ダウンロード中: ${FFMPEG_URL}"
    curl -L --progress-bar -o "${FFMPEG_ARCHIVE}" "${FFMPEG_URL}"
    echo "  ダウンロード完了。"
else
    echo "  既存: ${FFMPEG_ARCHIVE}"
fi

if [ ! -d "${FFMPEG_SRC_DIR}" ]; then
    echo "  展開中..."
    tar xjf "${FFMPEG_ARCHIVE}"
    echo "  展開完了。"
else
    echo "  既存: ${FFMPEG_SRC_DIR}/"
fi

# ============================================================
# [2/6] NVIDIA nv-codec-headers
#   NVENC (encode) / NVDEC・CUVID (decode) に必要
#   ランタイム: NVIDIA GPU + ドライバのみで動作
# ============================================================
echo ""
echo "[2/6] NVIDIA nv-codec-headers (${NV_CODEC_TAG})..."
cd "${BUILD_ROOT}"

if [ ! -f "${NV_HEADERS_ARCHIVE}" ]; then
    echo "  ダウンロード中..."
    curl -L --progress-bar -o "${NV_HEADERS_ARCHIVE}" "${NV_HEADERS_URL}"
fi

if [ ! -d "${NV_HEADERS_SRC_DIR}" ]; then
    tar xzf "${NV_HEADERS_ARCHIVE}"
fi

# ヘッダーを deps に手動コピー (install コマンド依存を回避)
# ディレクトリ存在でチェック (ls *.h は set -euo pipefail 環境でディレクトリ未存在時に失敗するため使用しない)
if [ ! -d "${DEPS_DIR}/include/ffnvcodec" ]; then
    mkdir -p "${DEPS_DIR}/include/ffnvcodec"
    cp "${NV_HEADERS_SRC_DIR}/include/ffnvcodec/"*.h "${DEPS_DIR}/include/ffnvcodec/"
    echo "  NVIDIA nv-codec-headers → deps/include/ffnvcodec/"
else
    echo "  既存: deps/include/ffnvcodec/"
fi

# pkgconfig ファイルを生成 (常に上書き)
mkdir -p "${DEPS_DIR}/lib/pkgconfig"
cat > "${DEPS_DIR}/lib/pkgconfig/ffnvcodec.pc" << EOF
prefix=${DEPS_DIR}
includedir=\${prefix}/include

Name: ffnvcodec
Description: FFmpeg version of Nvidia Codec SDK headers
Version: ${NV_CODEC_TAG#n}
Cflags: -I\${includedir}
EOF
echo "  ffnvcodec.pc → deps/lib/pkgconfig/"

# ============================================================
# [3/6] AMD AMF SDK headers
#   AMF encode/decode に必要
#   ランタイム: AMD GPU + ドライバのみで動作
# ============================================================
echo ""
echo "[3/6] AMD AMF SDK headers (v${AMF_VERSION})..."
cd "${BUILD_ROOT}"

if [ ! -f "${AMF_ARCHIVE}" ]; then
    echo "  ダウンロード中..."
    curl -L --progress-bar -o "${AMF_ARCHIVE}" "${AMF_URL}"
fi

if [ ! -d "${AMF_SRC_DIR}" ]; then
    tar xzf "${AMF_ARCHIVE}"
fi

# FFmpeg は AMF/core/Factory.h を参照するため AMF/ 以下に配置
if [ ! -d "${DEPS_DIR}/include/AMF" ]; then
    mkdir -p "${DEPS_DIR}/include/AMF"
    cp -r "${AMF_SRC_DIR}/amf/public/include/." "${DEPS_DIR}/include/AMF/"
    echo "  AMD AMF headers → deps/include/AMF/"
else
    echo "  既存: deps/include/AMF/"
fi

# ============================================================
# [4/6] Configure
# ============================================================
echo ""
echo "[4/6] Configure 中..."
cd "${BUILD_ROOT}/${FFMPEG_SRC_DIR}"

# 前回のビルドキャッシュがあればクリーン
if [ -f "ffbuild/config.mak" ]; then
    echo "  前回のビルドをクリーン中..."
    make distclean 2>/dev/null || true
fi

export PKG_CONFIG_PATH="${DEPS_DIR}/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

./configure \
    --arch=x86_64 \
    --target-os=mingw32 \
    --enable-shared \
    --disable-static \
    --disable-debug \
    --enable-optimizations \
    --disable-doc \
    --disable-htmlpages \
    --disable-manpages \
    --disable-podpages \
    --disable-txtpages \
    --enable-w32threads \
    --disable-gpl \
    --disable-nonfree \
    --extra-cflags="-I${DEPS_DIR}/include" \
    --extra-ldflags="-L${DEPS_DIR}/lib" \
    --enable-d3d11va \
    --enable-dxva2 \
    --enable-ffnvcodec \
    --enable-cuda \
    --enable-cuvid \
    --enable-nvdec \
    --enable-nvenc \
    --enable-amf \
    --enable-avcodec \
    --enable-avformat \
    --enable-avutil \
    --enable-swscale \
    --enable-swresample \
    --enable-avfilter \
    --enable-avdevice \
    --prefix="${OUTPUT_DIR}"

# Windows では ln -s にシンボリックリンク権限が必要なため cp に置き換え
sed -i 's/^LN_S=ln -s -f$/LN_S=cp -f/' ffbuild/config.mak
echo "  LN_S → cp -f (Windows シンボリックリンク権限回避)"

# ============================================================
# [5/6] ビルド
# ============================================================
echo ""
echo "[5/6] ビルド中 ($(nproc) スレッド並列)..."
make -j"$(nproc)"

# ============================================================
# [6/6] インストール
# ============================================================
echo ""
echo "[6/6] インストール中..."
make install

# configure で有効になった HW accel を表示
echo ""
echo "============================================"
echo "  ビルド完了！"
echo ""
echo "  生成された DLL (output/bin/):"
for dll in "${OUTPUT_DIR}/bin/"*.dll; do
    if [ -e "${dll}" ]; then
        echo "    $(basename "${dll}")"
    fi
done
echo ""
echo "  有効な HW アクセラレーション:"
# grep が 1 件もマッチしないと pipefail でスクリプト全体が失敗扱いになるため || true を付ける
grep -E "^CONFIG_(NVENC|NVDEC|CUVID|CUDA|AMF|D3D11VA|DXVA2)=yes" ffbuild/config.mak \
    | sed 's/CONFIG_//; s/=yes//' \
    | while read -r f; do
        case "${f}" in
            NVENC)   echo "    NVIDIA NVENC  : ハードウェアエンコード" ;;
            NVDEC)   echo "    NVIDIA NVDEC  : ハードウェアデコード (hwaccel)" ;;
            CUVID)   echo "    NVIDIA CUVID  : ハードウェアデコード (demux)" ;;
            CUDA)    echo "    CUDA          : NVIDIA GPU 汎用処理" ;;
            AMF)     echo "    AMD AMF       : ハードウェアエンコード/デコード" ;;
            D3D11VA) echo "    D3D11VA       : Intel/AMD/NVIDIA ハードウェアデコード" ;;
            DXVA2)   echo "    DXVA2         : Intel/AMD/NVIDIA ハードウェアデコード (legacy)" ;;
        esac
    done || true
echo ""
echo "  FFmpeg.AutoGen での使用例:"
echo "    // NVIDIA エンコード"
echo "    var codec = AVCodec.FindEncoderByName(\"h264_nvenc\");"
echo "    // AMD エンコード"
echo "    var codec = AVCodec.FindEncoderByName(\"h264_amf\");"
echo "    // Intel D3D11VA デコード"
echo "    AVHWDeviceContext.CreateDerivedContext(AVHWDeviceType.D3D11VA);"
echo "============================================"
