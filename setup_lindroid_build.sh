#!/bin/bash
# Verified Build Setup Script: LMODroid 5.0 (Android 14) + Lindroid (lindroid-21)
# Target Device : Xiaomi POCO X3 Pro (vayu / bhima, SM8150, Linux 4.14)
# Tested Host   : Arch Linux / Omarchy (16 GB RAM + swap)
# Run with      : bash setup_lindroid_build.sh

set -euo pipefail

BUILD_DIR="${BUILD_DIR:-$HOME/android/lmodroid}"
SYNC_JOBS="${SYNC_JOBS:-4}"
BUILD_JOBS="${BUILD_JOBS:-6}"
LMODROID_BRANCH="fourteen"
LINDROID_BRANCH="lindroid-21"
LINEAGE_BRANCH="lineage-21"
KERNEL_BRANCH="lineage-22.2"

echo "=========================================================="
echo "LMODroid 5.0 (Android 14) + Lindroid Setup for POCO X3 Pro"
echo "=========================================================="
echo "Build directory : $BUILD_DIR"
echo "Sync jobs       : $SYNC_JOBS"
echo "Build jobs      : $BUILD_JOBS"
echo ""

# 1. Check dependencies
echo "[1/7] Memeriksa dependensi host..."
for cmd in repo git python3 java ccache xsltproc; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "ERROR: '$cmd' tidak ditemukan. Install paket build Arch Linux terlebih dahulu."
        exit 1
    fi
done

if ! git lfs version &>/dev/null; then
    echo "ERROR: 'git-lfs' tidak ditemukan. Install paket 'git-lfs' terlebih dahulu."
    exit 1
fi

if ! ldconfig -p | grep -q "libcrypt.so.1"; then
    echo "PERINGATAN: libcrypt.so.1 (libxcrypt-compat) tidak terdeteksi."
    echo "Install di Arch Linux: sudo pacman -S --needed libxcrypt-compat"
fi

git lfs install

# 2. Initialize LMODroid manifest
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

echo ""
echo "[2/7] Inisialisasi manifest LMODroid ($LMODROID_BRANCH)..."
if [[ ! -d ".repo" ]]; then
    repo init -u https://git.libremobileos.com/LMODroid/manifest.git -b "$LMODROID_BRANCH" --git-lfs
else
    echo "Direktori .repo sudah ada, melewati repo init."
fi

# 3. Write Lindroid local manifest
echo ""
echo "[3/7] Menulis .repo/local_manifests/lindroid.xml..."
mkdir -p .repo/local_manifests
cat > .repo/local_manifests/lindroid.xml << EOF
<?xml version="1.0" encoding="UTF-8"?>
<manifest>
  <remote name="lindroid" fetch="https://github.com/Linux-on-droid/" />

  <project path="vendor/lindroid" name="vendor_lindroid" remote="lindroid" revision="${LINDROID_BRANCH}" clone-depth="1" />
  <project path="external/lxc" name="external_lxc" remote="lindroid" revision="${LINDROID_BRANCH}" clone-depth="1" />
  <project path="external/libhybris" name="libhybris" remote="lindroid" revision="${LINDROID_BRANCH}" clone-depth="1" />
  <project path="vendor/extra" name="vendor_extra" remote="lindroid" revision="${LINDROID_BRANCH}" clone-depth="1" />
</manifest>
EOF

# 4. Sync sources
echo ""
echo "[4/7] Sinkronisasi source LMODroid + Lindroid..."
repo sync -c -j"$SYNC_JOBS" --force-sync --no-clone-bundle --no-tags

# 5. Clone device, common, hardware, vendor, and kernel trees
echo ""
echo "[5/7] Menarik tree vayu, sm8150-common, hardware, vendor, dan kernel..."
[[ -d "device/xiaomi/vayu" ]] || \
    git clone --depth=1 https://github.com/LineageOS/android_device_xiaomi_vayu.git -b "$LINEAGE_BRANCH" device/xiaomi/vayu
[[ -d "device/xiaomi/sm8150-common" ]] || \
    git clone --depth=1 https://github.com/LineageOS/android_device_xiaomi_sm8150-common.git -b "$LINEAGE_BRANCH" device/xiaomi/sm8150-common
[[ -d "hardware/xiaomi" ]] || \
    git clone --depth=1 https://github.com/LineageOS/android_hardware_xiaomi.git -b "$LINEAGE_BRANCH" hardware/xiaomi
[[ -d "vendor/xiaomi/vayu" ]] || \
    git clone --depth=1 https://github.com/TheMuppets/proprietary_vendor_xiaomi_vayu.git -b "$LINEAGE_BRANCH" vendor/xiaomi/vayu
[[ -d "vendor/xiaomi/sm8150-common" ]] || \
    git clone --depth=1 https://github.com/TheMuppets/proprietary_vendor_xiaomi_sm8150-common.git -b "$LINEAGE_BRANCH" vendor/xiaomi/sm8150-common
[[ -d "kernel/xiaomi/sm8150" ]] || \
    git clone --depth=1 https://github.com/LineageOS/android_kernel_xiaomi_sm8150.git -b "$KERNEL_BRANCH" kernel/xiaomi/sm8150

# 6. Adapt device trees from LineageOS to LMODroid + Lindroid
echo ""
echo "[6/7] Menyesuaikan device tree ke LMODroid + Lindroid..."

if [[ -f "device/xiaomi/vayu/lineage_vayu.mk" && ! -f "device/xiaomi/vayu/lmodroid_vayu.mk" ]]; then
    mv device/xiaomi/vayu/lineage_vayu.mk device/xiaomi/vayu/lmodroid_vayu.mk
fi

if [[ -f "device/xiaomi/vayu/lmodroid_vayu.mk" ]]; then
    sed -i 's|vendor/lineage/config/|vendor/lmodroid/config/|g' device/xiaomi/vayu/lmodroid_vayu.mk
    sed -i 's|PRODUCT_NAME := lineage_vayu|PRODUCT_NAME := lmodroid_vayu|g' device/xiaomi/vayu/lmodroid_vayu.mk
    if ! grep -q "vendor/lindroid/lindroid.mk" device/xiaomi/vayu/lmodroid_vayu.mk; then
        printf '\n# Lindroid integration\n$(call inherit-product, vendor/lindroid/lindroid.mk)\n' >> device/xiaomi/vayu/lmodroid_vayu.mk
    fi
fi

if [[ -f "device/xiaomi/vayu/AndroidProducts.mk" ]]; then
    sed -i 's|lineage_vayu|lmodroid_vayu|g' device/xiaomi/vayu/AndroidProducts.mk
fi

if [[ -f "device/xiaomi/vayu/BoardConfig.mk" ]]; then
    if ! grep -q "androidboot.selinux=permissive" device/xiaomi/vayu/BoardConfig.mk; then
        printf '\n# Lindroid requires SELinux permissive\nBOARD_KERNEL_CMDLINE += androidboot.selinux=permissive\n' >> device/xiaomi/vayu/BoardConfig.mk
    fi
fi

if [[ -f "device/xiaomi/sm8150-common/BoardConfigCommon.mk" ]]; then
    sed -i 's|vendor/lineage/config/|vendor/lmodroid/config/|g' device/xiaomi/sm8150-common/BoardConfigCommon.mk
fi

# 7. Integrate lindroid-drm-loopback, defconfig flags, & FCM SYSVIPC fix
echo ""
echo "[7/7] Mengintegrasikan driver EVDI Lindroid & konfigurasi kernel 4.14..."

KERNEL_DIR="kernel/xiaomi/sm8150"
EVDI_DIR="$KERNEL_DIR/drivers/gpu/drm/lindroid-drm-loopback"
[[ -d "$EVDI_DIR" ]] || \
    git clone --depth=1 https://github.com/Linux-on-droid/lindroid-drm-loopback.git "$EVDI_DIR"

DRM_KCONFIG="$KERNEL_DIR/drivers/gpu/drm/Kconfig"
if [[ -f "$DRM_KCONFIG" ]] && ! grep -q "lindroid-drm-loopback/Kconfig" "$DRM_KCONFIG"; then
    echo 'source "drivers/gpu/drm/lindroid-drm-loopback/Kconfig"' >> "$DRM_KCONFIG"
fi

DRM_MAKEFILE="$KERNEL_DIR/drivers/gpu/drm/Makefile"
if [[ -f "$DRM_MAKEFILE" ]] && ! grep -q "CONFIG_DRM_LINDROID_EVDI" "$DRM_MAKEFILE"; then
    echo 'obj-$(CONFIG_DRM_LINDROID_EVDI) += lindroid-drm-loopback/' >> "$DRM_MAKEFILE"
fi

DEFCONFIG="$KERNEL_DIR/arch/arm64/configs/vendor/sm8150-perf_defconfig"
if [[ -f "$DEFCONFIG" ]]; then
    for cfg in \
        "CONFIG_SYSVIPC=y" \
        "CONFIG_UTS_NS=y" \
        "CONFIG_PID_NS=y" \
        "CONFIG_IPC_NS=y" \
        "CONFIG_USER_NS=y" \
        "CONFIG_NET_NS=y" \
        "CONFIG_CGROUP_DEVICE=y" \
        "CONFIG_CGROUP_FREEZER=y" \
        "CONFIG_DRM_LINDROID_EVDI=y" \
        "CONFIG_TMPFS_POSIX_ACL=y"; do
        KEY="${cfg%%=*}"
        if ! grep -q "^${KEY}=" "$DEFCONFIG"; then
            echo "$cfg" >> "$DEFCONFIG"
        fi
    done
fi

if [[ -d "kernel/configs" ]]; then
    find kernel/configs -name "android-base.config" -exec sed -i '/# CONFIG_SYSVIPC is not set/d' {} +
fi

echo ""
echo "=========================================================="
echo "Setup selesai!"
echo "=========================================================="
echo ""
echo "1. Uji build kernel (bootimage) terlebih dahulu:"
echo "   cd $BUILD_DIR && systemd-inhibit --what=sleep:idle bash -c '"
echo "     export USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache CCACHE_DIR=\$HOME/.ccache"
echo "     source build/envsetup.sh && breakfast vayu && mka bootimage -j8"
echo "   ' 2>&1 | tee bootimage.log"
echo ""
echo "2. Jika bootimage sukses & flag kernel aktif di .config, lanjutkan full build:"
echo "   cd $BUILD_DIR && systemd-inhibit --what=sleep:idle bash -c '"
echo "     export USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache CCACHE_DIR=\$HOME/.ccache"
echo "     source build/envsetup.sh && breakfast vayu && mka bacon -j$BUILD_JOBS"
echo "   ' 2>&1 | tee bacon.log"
