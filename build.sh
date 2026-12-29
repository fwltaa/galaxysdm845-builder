#!/usr/bin/env bash
set -euo pipefail

root=$PWD
clang=clang-r596125
mkdir clang
curl -fsSL --retry 3 "https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/tags/android-17.0.0_r1/$clang.tar.gz" | tar xz -C clang &
clang_pid=$!
git clone --depth=1 --single-branch -b lineage-24.0 \
  https://gitlab.com/vanadium-oss/sdm845/samsung/galaxysdm845/lineage-trees-4.19/android_kernel_samsung_sdm845.git kernel
wait "$clang_pid"
export PATH=$root/clang/bin:$PATH
clang --version

cd kernel
hash=$(git rev-parse --short=8 HEAD)
git log -1 --oneline
curl -fLSs "https://raw.githubusercontent.com/doubledashdot/sKernelSU/master/kernel/setup.sh" | bash -s master
test -f drivers/kernelsu/Kconfig
test "$(git -C KernelSU branch --show-current)" = master
git -C KernelSU log -1 --oneline

export ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu-
export KBUILD_BUILD_USER=vanadium KBUILD_BUILD_HOST=$DEVICE
make O=out "lineage_${DEVICE}_defconfig"
scripts/config --file out/.config -e KSU -d DEBUG_INFO
make O=out olddefconfig
grep -Fx CONFIG_KSU=y out/.config
make -j"$(nproc)" O=out Image.gz-dtb
grep -w kernelsu_init out/System.map

cd "$root"
mkdir ak3
curl -fsSL https://codeload.github.com/osm0sis/AnyKernel3/tar.gz/41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1 | tar xz -C ak3 --strip-components=1
cp kernel/out/arch/arm64/boot/Image.gz-dtb anykernel.sh ak3/
cd ak3
sed -i "s/@HASH@/$hash/; s/@DEVICE@/$DEVICE/" anykernel.sh
zip="vanadium-$hash-sksu-$DEVICE.zip"
zip -qr "$root/$zip" META-INF tools anykernel.sh Image.gz-dtb
cd "$root"
unzip -tq "$zip"
sha256sum "$zip" | tee -a "$GITHUB_STEP_SUMMARY"
echo "zip=$zip" >> "$GITHUB_OUTPUT"
