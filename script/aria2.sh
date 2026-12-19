#!/bin/bash
set -e

download_dir="./downloads"
save_path="../DownKyi.Core/Binary"
aria2_version="1.37.0"
aria2_url="https://github.com/aria2/aria2/releases/download/release-${aria2_version}/aria2-${aria2_version}.tar.gz"
script_dir="$(cd "$(dirname "$0")" && pwd)"
patch_file="$script_dir/aria2-range.patch"

if [ ! -d "$download_dir" ]; then
  mkdir "$download_dir"
fi

create_dir() {
  if [ ! -d "$1" ]; then
    mkdir -p "$1"
  fi
}

build_aria2() {
  local target="$1"
  shift
  local save="$save_path/$target/aria2"
  create_dir "$save"
  local save_abs
  save_abs="$(cd "$save" && pwd)"
  local build_dir
  build_dir="$(mktemp -d)"

  curl -fsSL "$aria2_url" -o "$build_dir/aria2.tar.gz"
  tar -xzf "$build_dir/aria2.tar.gz" -C "$build_dir"
  (
    cd "$build_dir/aria2-${aria2_version}"
    patch -p1 < "$patch_file"
    if [ "$target" = "win-x64" ]; then
      export CPPFLAGS="-I/usr/x86_64-w64-mingw32/include"
      export LDFLAGS="-L/usr/x86_64-w64-mingw32/lib"
      export ARIA2_STATIC=yes
      if [ -x /usr/bin/x86_64-w64-mingw32-g++-posix ]; then
        export CC=/usr/bin/x86_64-w64-mingw32-gcc-posix
        export CXX=/usr/bin/x86_64-w64-mingw32-g++-posix
      fi
    fi
    CFLAGS="-O2" CXXFLAGS="-O2" ./configure --enable-static --disable-shared \
      --disable-nls --disable-metalink --disable-bittorrent --disable-websocket \
      --disable-dependency-tracking --without-libxml2 --without-libexpat \
      --without-sqlite3 --without-libssh2 --without-libcares \
      --without-libgcrypt --without-libnettle --without-libgmp "$@"
    make -j"$(nproc)"
    if [ "$target" = "win-x64" ]; then
      cp src/aria2c.exe "$save_abs/aria2c.exe"
    else
      cp src/aria2c "$save_abs/aria2c"
      chmod +x "$save_abs/aria2c"
    fi
  )
  rm -rf "$build_dir"
}

install_linux_deps() {
  if ! command -v g++ >/dev/null 2>&1 || ! command -v pkg-config >/dev/null 2>&1 || \
     ! command -v patch >/dev/null 2>&1 || ! pkg-config --exists openssl zlib; then
    sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
      build-essential pkg-config libssl-dev zlib1g-dev patch
  fi
}

install_windows_deps() {
  sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    build-essential pkg-config patch gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64 libz-mingw-w64-dev
}

download_aria2() {
  local download_url
  local save
  case $1 in
  linux-x64|linux-arm64)
    install_linux_deps
    build_aria2 "$1" --without-gnutls --without-appletls --without-wintls
    ;;
  win-x64)
    install_windows_deps
    build_aria2 "$1" --host=x86_64-w64-mingw32 --without-openssl --without-gnutls \
      --without-appletls
    ;;
  osx-x64)
    save="$save_path/$1/aria2"
    download_url="https://github.com/yaobiao131/downkyi-aria2-static-build/releases/download/1.37.0/aria2-x86_64-apple-darwin_static.zip"
    curl -kL "$download_url" -o "$download_dir/aria2.zip"
    create_dir "$save"
    unzip -o -d "$save" "$download_dir/aria2.zip"
    chmod +x "$save/aria2c"
    ;;
  osx-arm64)
    save="$save_path/$1/aria2"
    download_url="https://github.com/yaobiao131/downkyi-aria2-static-build/releases/download/1.37.0/aria2-aarch64-apple-darwin_static.zip"
    curl -kL "$download_url" -o "$download_dir/aria2.zip"
    create_dir "$save"
    unzip -o -d "$save" "$download_dir/aria2.zip"
    chmod +x "$save/aria2c"
    ;;
  esac
}

download_aria2 "$@"
