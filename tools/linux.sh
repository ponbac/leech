#!/bin/sh
# Builds or tests Leech on Linux. The window needs the headers of the desktop libraries in
# README.md. `--headless` leaves the window out and needs only Clang and LLD.
#
#   tools/linux.sh build [--headless] [-- BLOOD ARGS]
#   tools/linux.sh test [--headless] [-- BLOOD ARGS]
set -eu

usage() { echo "usage: tools/linux.sh build|test [--headless] [-- BLOOD ARGS]" >&2; exit 2; }
[ $# -gt 0 ] || usage
command=$1; shift
case $command in build|test) ;; *) usage ;; esac
flavor=desktop
if [ "${1-}" = --headless ]; then flavor=headless; shift; fi
if [ $# -gt 0 ]; then [ "$1" = -- ] || usage; shift; fi

cd "$(dirname "$0")/.."
command -v clang >/dev/null || { echo "linux.sh: Clang is missing" >&2; exit 1; }
if ! command -v blood >/dev/null; then PATH="$HOME/.blood/bin:$PATH"; export PATH; fi
command -v blood >/dev/null || { echo "linux.sh: Blood is missing. See https://blood-lang.org" >&2; exit 1; }

# Blood accepts headers only from the source tree, the system, and the installation that the
# compiler belongs to. So Leech gets an installation of its own: a small `clang` next to the
# headers and the library of wgpu.
prefix=$PWD/.blood/linux/$flavor
mkdir -p "$prefix/bin"

if [ "$flavor" = desktop ]; then
    version=v29.0.1.1
    sum=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a
    [ "$(uname -m)" = x86_64 ] || { echo "linux.sh: the window is only built for x86_64. Use --headless." >&2; exit 1; }
    printf '#ifndef __has_embed\n#error\n#endif\n' | clang -std=c23 -E -o /dev/null - 2>/dev/null || { echo "linux.sh: the window needs Clang 19 or newer" >&2; exit 1; }
    if [ "$(cat "$prefix/wgpu" 2>/dev/null)" != "$version" ]; then
        zip=$prefix/wgpu.zip
        curl -fsSL --retry 3 -o "$zip" "https://github.com/gfx-rs/wgpu-native/releases/download/$version/wgpu-linux-x86_64-release.zip"
        echo "$sum  $zip" | sha256sum -c - >/dev/null
        rm -rf "$prefix/include" "$prefix/lib"
        unzip -q "$zip" 'include/*' lib/libwgpu_native.a -d "$prefix"
        rm "$zip"
        echo "$version" > "$prefix/wgpu"
    fi
    # Blood builds the C sources of packages without inline assembly, which the library uses only
    # to name what it links with. Without __ELF__ it leaves that out, and the names are here.
    cat > "$prefix/bin/clang" <<'WRAP'
#!/bin/sh
prefix=$(dirname "$(dirname "$(readlink -f "$0")")")
link=1
ui=
for a in "$@"; do case $a in -c|-S|-E|-M|-MM|-fsyntax-only) link= ;; */linux/*.c) ui=-U__ELF__ ;; esac; done
if [ "$link" ]; then
    set -- "$@" "-L$prefix/lib" -Wl,--push-state,--as-needed -lwayland-client -lxkbcommon -lxcb -lxcb-randr -lharfbuzz -lfontconfig -lfreetype -ldbus-1 -lm -Wl,-Bstatic -lwgpu_native -Wl,-Bdynamic -lvulkan -Wl,--pop-state
fi
exec "CLANG" -Qunused-arguments -DUI_LINUX_HAS_WGPU=1 "-I$prefix/include" $ui "$@"
WRAP
else
    # Without __has_include the library finds no desktop headers and builds its empty window.
    cat > "$prefix/bin/clang" <<'WRAP'
#!/bin/sh
ui=
for a in "$@"; do case $a in */linux/*.c) ui="-U__ELF__ -U__has_include -Wno-builtin-macro-redefined" ;; esac; done
exec "CLANG" -Qunused-arguments -DLEECH_HEADLESS $ui "$@"
WRAP
fi
sed -i "s|CLANG|$(command -v clang)|" "$prefix/bin/clang"
chmod +x "$prefix/bin/clang"

BLOOD_CC=$prefix/bin/clang
export BLOOD_CC
if [ "$command" = test ]; then exec blood test "$@"; fi
exec blood build leech.main -o leech "$@"
