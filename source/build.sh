#!/bin/bash
# Builds printer/guppyscreen from the GuppyScreen source and the patches in this folder.
# Needs Linux x86-64, git, make, cmake, curl. Run: bash source/build.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
work=${1:-$PWD/guppy-build}
mkdir -p "$work" && cd "$work"

if [ ! -d guppyscreen ]; then
  git clone https://github.com/ballaswag/guppyscreen
  cd guppyscreen
  git checkout -q 07409cb031bbbfc57cd7817ba295e5385e3d5565
  git submodule update --init
  git -C lv_drivers apply ../patches/0001-lv_driver_fb_ioctls.patch
  git -C spdlog apply ../patches/0002-spdlog_fmt_initializer_list.patch
  # lvgl.patch already contains 0003-lvgl-dpi-text-scale.patch
  git -C lvgl apply "$here/lvgl.patch"
  git apply "$here/guppyscreen.patch"
  cd ..
fi

if [ ! -d toolchain ]; then
  curl -fL -o toolchain.tar.gz https://github.com/ballaswag/k1-discovery/releases/download/1.0.0/mips-gcc720-glibc229.tar.gz
  mkdir toolchain && tar xzf toolchain.tar.gz -C toolchain
fi

export PATH="$work/toolchain/mips-gcc720-glibc229/bin:$PATH"
export CROSS_COMPILE=mips-linux-gnu- CC=mips-linux-gnu-gcc CXX=mips-linux-gnu-g++
export GUPPY_SMALL_SCREEN=true EVDEV_CALIBRATE=true GUPPYSCREEN_VERSION=custom-layout-4

cd guppyscreen
make wpaclient
make libhv.a
make libspdlog.a
make -j"$(nproc)"
mips-linux-gnu-strip -o "$here/../printer/guppyscreen" build/bin/guppyscreen
echo "Done: printer/guppyscreen"
