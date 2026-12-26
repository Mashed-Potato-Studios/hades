#!/bin/sh
# Builds the Hades server for Linux on this computer and packs it with its install scripts:
#     scripts/build-server.sh x64|arm64 FOLDER
# Needs clang and lld 21 (`brew install llvm@21 lld@21`; elsewhere set CLANG and LLD). The first run fetches the
# C library's and OpenSSL's files from Alpine, about 75 MB, and keeps what it needs of them, about 60 MB.
set -eu
cd "$(dirname "$0")/.."
case "${1:-}" in x64) arch=x86_64;; arm64) arch=aarch64;; *) echo "Say x64 or arm64, and a folder for the result."; exit 1;; esac
out="${2:?Name a folder for the result.}"
clang="${CLANG:-/opt/homebrew/opt/llvm@21/bin/clang}"
lld="${LLD:-/opt/homebrew/opt/lld@21/bin/ld.lld}"
for tool in "$clang" "$lld"; do [ -x "$tool" ] || { echo "$tool is missing. See the top of this script."; exit 1; }; done
root="${HADES_SYSROOT:-$HOME/.cache/hades-sysroot}/$arch-2"
# Alpine removes a file when a newer one takes its place. Then the names and sums here have to be renewed.
sums_x86_64="
4fd10bd05784f596e5ff0adc724a94b71380fac0ac276bd257dd861e8b5822e6 gcc-14.2.0-r6.apk
04f3467bc967e705221a843fe4d3de5850db826e571686e0c0ed453d38cb5c59 libgcc-14.2.0-r6.apk
b0d7184f0e8d926961b82dff3d8a6a1f85db100dfc97e3fa1e6a25bbe9fd0f71 linux-headers-6.14.2-r0.apk
359890bc7c4dc5fee7a85192de60a471c987e4664767288578beca60a44db2c8 musl-1.2.5-r13.apk
2ca496dd68c0b340b50cf9940bc2f3312eac8b56ec2d3284a621be6f0c09ffb1 musl-dev-1.2.5-r13.apk
cef8bd414bbf8921f193984493affaf18d2b5ae588382acf5c704bcd9f207494 openssl-dev-3.5.10-r0.apk
8425a84dd3782a28947556cb0f912c3a64d18d30fe7f7bb123490386d33dab10 openssl-libs-static-3.5.10-r0.apk"
sums_aarch64="
0224b985a055ef90324dee9a65c5683f28499f0798db23cae90b40ebba620772 gcc-14.2.0-r6.apk
ba1835eec3ad8a120efd3d5020e561d53553a0513763a08f509e3ce6d4baa9ca libgcc-14.2.0-r6.apk
08bc7264055d4ceca249e21f47875ccd7ae2dc7eaf49e235a83b1059e06d9089 linux-headers-6.14.2-r0.apk
d616c430bcbe0bf452b7f6ea2669f2cad14e85644a7599f4f495115d021742ef musl-1.2.5-r13.apk
9d100736f645f15c01da723c9bafd8a843ae847ef4334aa4c0f53405dcfa4dff musl-dev-1.2.5-r13.apk
5deb44f9839386730f68a6aa3f9002eaca819cf7b490b2ce014c15dface8d0ba openssl-dev-3.5.10-r0.apk
40282186938383d7f2860ee793d1f43c002076528d2b6f2d450f78fa338d651e openssl-libs-static-3.5.10-r0.apk"
if [ ! -e "$root/complete" ]; then
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    mkdir -p "$work/root"
    eval "sums=\$sums_$arch"
    echo "$sums" | while read -r sum file; do
        [ -n "$file" ] || continue
        curl -q -s -f -m 300 -o "$work/$file" "https://dl-cdn.alpinelinux.org/alpine/v3.22/main/$arch/$file" || { echo "$file is not there any more."; exit 1; }
        echo "$sum  $work/$file" | shasum -a 256 -c - >/dev/null || { echo "$file is not the file this script knows."; exit 1; }
        # Of the compiler only the start files and its own small library are needed.
        case "$file" in
            gcc-*) set -- --include '*crt*.o' --include '*libgcc*' ;;
            openssl-dev-*) set -- --include 'usr/include/openssl' ;;
            openssl-libs-static-*) set -- --include 'usr/lib/libcrypto.a' ;;
            *) set -- ;;
        esac
        tar xzf "$work/$file" -C "$work/root" "$@" 2>/dev/null
        rm "$work/$file"
    done
    rm -rf "$root"; mkdir -p "$(dirname "$root")"
    touch "$work/root/complete"
    mv "$work/root" "$root"
fi
gcc="$(echo "$root"/usr/lib/gcc/*/*)"
mkdir -p "$out/hades-server-$1"
kit="$(cd "$out/hades-server-$1" && pwd)"
cc="$root/cc.sh"
printf '#!/bin/sh\nexec "%s" -Qunused-arguments --ld-path="%s" -B"%s" -L"%s" "$@"\n' "$clang" "$lld" "$gcc" "$gcc" > "$cc"
chmod +x "$cc"
BLOOD_MUSL_SYSROOT="$root" BLOOD_CC="$cc" blood build hades.server.main --target "$arch-unknown-linux-musl" --release -o "$kit/hades-server"
cp deploy/* "$kit/"
tar czf "$out/hades-server-$1.tar.gz" -C "$out" "hades-server-$1"
echo "Packed: $out/hades-server-$1.tar.gz"
