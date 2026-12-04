# LMODroid 5.0 (Android 14) + Lindroid untuk POCO X3 Pro (`vayu`)

Dokumentasi lengkap dan terverifikasi untuk membangun, mem-flash, dan menjalankan custom ROM **LibreMobileOS (LMODroid) 5.0 (Android 14)** yang terintegrasi dengan **Lindroid (`lindroid-21`)** untuk **Xiaomi POCO X3 Pro (`vayu` / `bhima`, Qualcomm SM8150 / Snapdragon 860)** menggunakan host **Arch Linux / Omarchy**.

## Ringkasan Build Terverifikasi

| Komponen | Detail | 
| ----- | ----- | 
| **ROM Base** | [LMODroid/manifest](https://github.com/LMODroid/manifest) branch `fourteen` (`BUILD_ID=AP2A.240905.003`, `userdebug`) | 
| **Integrasi Lindroid** | [Linux-on-droid](https://github.com/Linux-on-droid/vendor_lindroid/blob/lindroid-22.1/README.md) branch `lindroid-21` (`vendor/lindroid`, `external/lxc`, `external/libhybris`, `vendor/extra`) | 
| **Device & Hardware Tree** | LineageOS `lineage-21` (`device/xiaomi/vayu`, [sm8150-common](https://github.com/LineageOS/android_device_xiaomi_sm8150-common), `hardware/xiaomi`) | 
| **Vendor Blobs** | TheMuppets `lineage-21` (`vayu` & `sm8150-common`, basis firmware `V14.0.3.0.TJUMIXM`) | 
| **Kernel** | [LineageOS/android_kernel_xiaomi_sm8150](https://github.com/LineageOS/android_kernel_xiaomi_sm8150.git) branch `lineage-22.2` (Linux `4.14.356-openela-rc1-perf`) + [lindroid-drm-loopback](https://github.com/Linux-on-droid/lindroid-drm-loopback) | 
| **SELinux Cmdline** | `androidboot.selinux=permissive` | 
| **Host Build** | Arch Linux / Omarchy, RAM 16 GB (14 GiB usable) + 29 GiB swap, ~284 GB ruang kosong | 
| **Hasil Build** | `out/target/product/vayu/LMODroid-5.0-20261126-2332-UNOFFICIAL-vayu.zip` (1.7 GB), `boot.img` (134 MB), `recovery.img` (134 MB) — selesai dalam `05:14:10` dengan `-j6` | 

## 1. Persiapan Host (Arch Linux / Omarchy)

### Install Paket Build & Flashing

Pasang paket build Android, [android-tools](https://archlinux.org/packages/extra/x86_64/android-tools/), [android-udev](https://archlinux.org/packages/extra/any/android-udev/), serta **`libxcrypt-compat`** (wajib di Arch agar `perl` tidak gagal mencari `libcrypt.so.1` saat memproses `kheaders_data.tar.xz`):

```
sudo pacman -S --needed --noconfirm \
  repo jdk17-openjdk android-tools android-udev \
  base-devel python python-pip git git-lfs lzop bison gperf \
  zip unzip curl libxml2 libxslt ncurses libxcrypt-compat \
  schedtool pigz ccache bc cpio

sudo udevadm control --reload-rules && sudo udevadm trigger

```

### Konfigurasi Git, Git LFS, dan `ccache`

```
git lfs install
git config --global user.name "Nama Kamu"
git config --global user.email "email-kamu@domain.com"
git config --global color.ui true

export CCACHE_DIR="$HOME/.ccache"
ccache -M 50G

```

## 2. Sinkronisasi Source LMODroid & Lindroid

Inisialisasi workspace di `~/android/lmodroid` dan tambahkan local manifest untuk komponen Lindroid (`lindroid-21`), mengacu pada [panduan userspace Lindroid](https://github.com/zorrobyte/razr-fold-2026-lindroid-lineage/blob/main/docs/lindroid-userspace.md):

```
mkdir -p ~/android/lmodroid
cd ~/android/lmodroid

repo init -u https://git.libremobileos.com/LMODroid/manifest.git -b fourteen --git-lfs

```

Buat file `.repo/local_manifests/lindroid.xml`:

```
<?xml version="1.0" encoding="UTF-8"?>
<manifest>
  <remote name="lindroid" fetch="https://github.com/Linux-on-droid/" />

  <project path="vendor/lindroid" name="vendor_lindroid" remote="lindroid" revision="lindroid-21" />
  <project path="external/lxc" name="external_lxc" remote="lindroid" revision="lindroid-21" />
  <project path="external/libhybris" name="libhybris" remote="lindroid" revision="lindroid-21" />
  <project path="vendor/extra" name="vendor_extra" remote="lindroid" revision="lindroid-21" />
</manifest>

```

Jalankan sinkronisasi source:

```
repo sync -c -j4 --force-sync --no-clone-bundle --no-tags

```

## 3. Setup Device Tree, Vendor Blobs, Hardware, & Kernel (`vayu`)

Karena LMODroid tidak menyediakan branch `fourteen` untuk `vayu`, gunakan kombinasi tree LineageOS `lineage-21` dan kernel SM8150 `lineage-22.2`:

```
cd ~/android/lmodroid

# Device, common, dan hardware tree (LineageOS 21 / Android 14)
git clone --depth=1 https://github.com/LineageOS/android_device_xiaomi_vayu.git -b lineage-21 device/xiaomi/vayu
git clone --depth=1 https://github.com/LineageOS/android_device_xiaomi_sm8150-common.git -b lineage-21 device/xiaomi/sm8150-common
git clone --depth=1 https://github.com/LineageOS/android_hardware_xiaomi.git -b lineage-21 hardware/xiaomi

# Proprietary vendor blobs (TheMuppets)
git clone --depth=1 https://github.com/TheMuppets/proprietary_vendor_xiaomi_vayu.git -b lineage-21 vendor/xiaomi/vayu
git clone --depth=1 https://github.com/TheMuppets/proprietary_vendor_xiaomi_sm8150-common.git -b lineage-21 vendor/xiaomi/sm8150-common

# Kernel SM8150 Linux 4.14 (branch lineage-22.2 karena lineage-21 sudah tidak tersedia)
git clone --depth=1 https://github.com/LineageOS/android_kernel_xiaomi_sm8150.git -b lineage-22.2 kernel/xiaomi/sm8150

```

### Adaptasi Device Tree ke LMODroid + Lindroid

1. **Ubah produk `lineage_vayu` menjadi `lmodroid_vayu`** di `device/xiaomi/vayu/AndroidProducts.mk` dan `device/xiaomi/vayu/lmodroid_vayu.mk` (salin/rename dari `lineage_vayu.mk`, sesuaikan `PRODUCT_NAME := lmodroid_vayu` dan path inherit `vendor/lmodroid/config/common_full_phone.mk`).

2. **Sertakan Lindroid** di `device/xiaomi/vayu/lmodroid_vayu.mk`:

   ```
   $(call inherit-product, vendor/lindroid/lindroid.mk)
   
   ```

3. **Aktifkan SELinux permissive** di `device/xiaomi/vayu/BoardConfig.mk`:

   ```
   BOARD_KERNEL_CMDLINE += androidboot.selinux=permissive
   
   ```

4. **Perbaiki path `vendor/lineage/config/` di `device/xiaomi/sm8150-common/BoardConfigCommon.mk`** (baris 161 dan 246) agar mengarah ke `vendor/lmodroid/config/` (`BoardConfigReservedSize.mk` dan `device_framework_matrix.xml`):

   ```
   sed -i 's|vendor/lineage/config/|vendor/lmodroid/config/|g' device/xiaomi/sm8150-common/BoardConfigCommon.mk
   
   ```

   *(Biarkan `#include <vendor/lineage/touch/1.0/IHighTouchPollingRate.h>` di `hardware/xiaomi/hidl/touch/HighTouchPollingRate.h` tetap utuh).*

## 4. Integrasi Driver EVDI Lindroid & Konfigurasi Kernel 4.14

### Hubungkan `lindroid-drm-loopback`

```
cd ~/android/lmodroid
KERNEL_DIR="kernel/xiaomi/sm8150"

git clone --depth=1 https://github.com/Linux-on-droid/lindroid-drm-loopback.git \
  "$KERNEL_DIR/drivers/gpu/drm/lindroid-drm-loopback"

# Sambungkan ke Kconfig dan Makefile DRM
echo 'source "drivers/gpu/drm/lindroid-drm-loopback/Kconfig"' >> "$KERNEL_DIR/drivers/gpu/drm/Kconfig"
echo 'obj-$(CONFIG_DRM_LINDROID_EVDI) += lindroid-drm-loopback/' >> "$KERNEL_DIR/drivers/gpu/drm/Makefile"

```

### Aktifkan Flag Kernel Lindroid di Defconfig

Tambahkan seluruh flag wajib berikut ke `kernel/xiaomi/sm8150/arch/arm64/configs/vendor/sm8150-perf_defconfig`:

```
CONFIG_SYSVIPC=y
CONFIG_UTS_NS=y
CONFIG_PID_NS=y
CONFIG_IPC_NS=y
CONFIG_USER_NS=y
CONFIG_NET_NS=y
CONFIG_CGROUP_DEVICE=y
CONFIG_CGROUP_FREEZER=y
CONFIG_DRM_LINDROID_EVDI=y
CONFIG_TMPFS_POSIX_ACL=y

```

### Perbaiki Konflik FCM (`CONFIG_SYSVIPC`)

Hapus larangan `CONFIG_SYSVIPC` dari konfigurasi kernel Android agar build tidak gagal saat pengecekan Framework Compatibility Matrix (FCM):

```
sed -i '/# CONFIG_SYSVIPC is not set/d' kernel/configs/*/*/android-base.config

```

## 5. Kompilasi `bootimage` & Full ROM

### Tahap 1 — Uji Build Kernel & Verifikasi `.config`

```
cd ~/android/lmodroid
systemd-inhibit --what=sleep:idle bash -c '
  export USE_CCACHE=1
  export CCACHE_EXEC=/usr/bin/ccache
  export CCACHE_DIR="$HOME/.ccache"
  source build/envsetup.sh
  breakfast vayu
  mka bootimage -j8
' 2>&1 | tee bootimage.log

```

Pastikan seluruh flag Lindroid benar-benar aktif (`=y`) di hasil `.config` kernel:

```
grep -E "CONFIG_SYSVIPC=|CONFIG_USER_NS=|CONFIG_UTS_NS=|CONFIG_IPC_NS=|CONFIG_PID_NS=|CONFIG_NET_NS=|CONFIG_CGROUP_DEVICE=|CONFIG_CGROUP_FREEZER=|CONFIG_TMPFS_POSIX_ACL=|CONFIG_DRM_KMS_HELPER=|CONFIG_DRM_LINDROID_EVDI=" \
  out/target/product/vayu/obj/KERNEL_OBJ/.config

```

### Tahap 2 — Full Build ROM (`mka bacon`)

Untuk laptop RAM 16 GB + swap besar, gunakan `-j6` dan bungkus dengan `systemd-inhibit` agar laptop tidak masuk mode sleep saat build berjalan:

```
cd ~/android/lmodroid
systemd-inhibit --what=sleep:idle bash -c '
  export USE_CCACHE=1
  export CCACHE_EXEC=/usr/bin/ccache
  export CCACHE_DIR="$HOME/.ccache"
  source build/envsetup.sh
  breakfast vayu
  mka bacon -j6
' 2>&1 | tee bacon.log

```

Output build tersimpan di `out/target/product/vayu/`:

* `LMODroid-5.0-*.zip` (paket ROM flashable utama; sudah mencakup `boot.img` di dalamnya)

* `recovery.img` (LMODroid Recovery)

* `boot.img` (cadangan boot image)

## 6. Flashing ke POCO X3 Pro (`vayu`)

Pastikan data sudah di-backup dan firmware perangkat sudah berada di basis **MIUI 14 / Android 13** (`V14.0.3.0.TJUMIXM`), sesuai panduan [ArchWiki Android Debug Bridge](https://wiki.archlinux.org/title/Android_Debug_Bridge).

1. Masuk ke mode **Fastboot** (matikan HP, tahan **Volume Down + Power**), lalu flash recovery:

   ```
   fastboot devices
   fastboot flash recovery ~/android/lmodroid/out/target/product/vayu/recovery.img
   fastboot reboot recovery
   
   ```

   *(Jika `fastboot` tidak mendeteksi izin USB, jalankan dengan `sudo fastboot ...` atau tambahkan user ke grup `adbusers`).*

2. Di **LMODroid Recovery**:

   * Pilih **Factory reset → Format data/factory reset** *(wajib untuk clean install)*.

   * Kembali ke menu utama, pilih **Apply update → Apply from ADB**.

3. Jalankan sideload ROM dari laptop:

   ```
   adb sideload ~/android/lmodroid/out/target/product/vayu/LMODroid-5.0-*.zip
   
   ```

   *(Jika muncul prompt signature verification karena build memakai `testkey`, pilih **Yes**. Progres berhenti di ~47% dengan `Total xfer: 1.00x` adalah normal).*

4. *(Opsional — microG)* Sebelum reboot ke sistem, kamu bisa langsung `adb sideload` paket microG:

   * [microG unofficial installer (by ale5000)](https://github.com/micro5k/microg-unofficial-installer/releases) — pilih file `-signed.zip`.

   * Alternatif ZIP: [MinMicroG CI Releases](https://github.com/FriendlyNeighborhoodShane/MinMicroG-abuse-CI/releases).

   * Alternatif APK resmi setelah boot: [microG GmsCore Releases](https://github.com/microg/GmsCore/releases) (`com.google.android.gms-*.apk` dan `com.android.vending-*.apk`), atau modul root [microG Installer Revived.... again](https://github.com/KernelSU-Modules-Repo/microg_installer_revived_again).

5. Pilih **Reboot system now**.

## 7. Setup & Penggunaan Container Lindroid

1. Unduh arsip rootfs dari [lindroid.org](https://www.lindroid.org/) (pastikan `etc/`, `bin/`, `usr/` berada di level root arsip).

2. Aktifkan **USB Debugging** dan **Rooted Debugging**, buka aplikasi Lindroid sekali lalu tutup, kemudian push rootfs dan buat container via ADB:

   ```
   adb push rootfs.tar.gz /data/data/org.lindroid.ui/files/
   adb shell -t lxc_create default -t lindroid -- -f /dev/fd/4 "4</data/data/org.lindroid.ui/files/rootfs.tar.gz"
   
   ```

3. Kredensial default container:

   * **User**: `lindroid`

   * **Password**: `lindroid`

4. Attach ke shell root container via ADB:

   ```
   adb shell -t lxc_attach default -- "/bin/bash -c \"source /etc/profile && exec su - root\""
   
   ```

### Menjalankan Aplikasi Wayland / KWin dari CLI

* **Dengan XDG hack (KWin manual):**

  ```
  export XDG_RUNTIME_DIR=/tmp/runtime-lindroid
  mkdir -p $XDG_RUNTIME_DIR
  chmod 700 $XDG_RUNTIME_DIR
  EGL_PLATFORM=wayland WAYLAND_DISPLAY=wayland-0 <APP>
  
  ```

* **Dengan Plasma via Display Manager (SDDM):**

  ```
  XDG_RUNTIME_DIR=/run/user/1000 EGL_PLATFORM=wayland WAYLAND_DISPLAY=wayland-0 <APP>
  
  ```

## 8. Troubleshooting & Catatan Penting

| Masalah | Solusi | 
| ----- | ----- | 
| **`libcrypt.so.1` hilang saat build `kheaders_data.tar.xz`** | Install `libxcrypt-compat` di Arch Linux (`sudo pacman -S libxcrypt-compat`). | 
| **`CONFIG_DRM_LINDROID_EVDI` tidak masuk ke `.config`** | `drivers/gpu/drm/Kconfig` tidak selalu punya baris `^endmenu`; append `source "drivers/gpu/drm/lindroid-drm-loopback/Kconfig"` langsung di akhir file, hapus `out/target/product/vayu/obj/KERNEL_OBJ/.config`, lalu rebuild `bootimage`. | 
| **`ninja: 'vendor/lineage/config/device_framework_matrix.xml' missing`** | Ganti `vendor/lineage/config/` menjadi `vendor/lmodroid/config/` di `device/xiaomi/sm8150-common/BoardConfigCommon.mk`. | 
| **Input / sentuhan bermasalah di Lindroid UI** | Cek apakah patch [Gerrit LMODroid #12936](https://gerrit.libremobileos.com/c/LMODroid/platform_frameworks_native/+/12936) sudah ter-merge di `frameworks/native`; jika belum, cherry-pick dan rebuild. | 
| **Soft reboot saat memulai container di Android 14+** | Terapkan workaround sementara dari Telegram Linux on Droid: [t.me/linux_on_droid/10346](https://t.me/linux_on_droid/10346). | 
| **OverlayFS gagal mount karena f2fs casefold** | Adaptasikan patch kernel dari [commit sm8450 ae700d3](https://github.com/android-kxxt/android_kernel_xiaomi_sm8450/commit/ae700d3d04a2cd8b34e1dae434b0fdc9cde535c7). | 
| **Konflik overwrite paket `apt` di dalam container** | Jalankan `sudo apt-get -o Dpkg::Options::="--force-overwrite"`. |
