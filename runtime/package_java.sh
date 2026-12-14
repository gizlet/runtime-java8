#!/bin/sh
# Stage the pinned JRE for PM, which already mounts the Runtime 1 interpreter.
set -eu
out=$1
meta_out=$2
unpack=/tmp/unpack
root=/tmp/runtime-root
mkdir -p "$unpack" "$root"

# Unpack locked standalone Debian forky packages and record binary -> source mapping.
python3 - "$unpack" /tmp/deb-meta.json <<'PY'
import json, pathlib, subprocess, sys

unpack = pathlib.Path(sys.argv[1])
meta_out = pathlib.Path(sys.argv[2])
debs = sorted(pathlib.Path("/in/debs").glob("*.deb"))
if not debs:
    sys.exit("No .deb inputs found in /in/debs")

pkgs = []
sources = set()
for deb in debs:
    pkg = subprocess.check_output(["dpkg-deb", "-f", str(deb), "Package"], text=True).strip()
    ver = subprocess.check_output(["dpkg-deb", "-f", str(deb), "Version"], text=True).strip()
    src_raw = subprocess.check_output(["dpkg-deb", "-f", str(deb), "Source"], text=True).strip()
    if src_raw:
        src_name, _, rest = src_raw.partition(" ")
        src_ver = rest.strip("()") or ver
    else:
        src_name, src_ver = pkg, ver
    pkgs.append({"name": pkg, "version": ver, "source": f"{src_name}={src_ver}"})
    sources.add(f"{src_name}={src_ver}")
    subprocess.check_call(["dpkg-deb", "-x", str(deb), str(unpack)])

meta_out.write_text(
    json.dumps({"packages": pkgs, "sources": sorted(sources)}, indent=2, sort_keys=True) + "\n",
    encoding="utf-8",
)
PY

tar -xzf /in/temurin8.tar.gz -C "$root" --strip-components=1 --no-same-owner
grep -Fxq 'JAVA_VERSION="1.8.0_514"' "$root/release"
grep -Fxq 'OS_ARCH="aarch64"' "$root/release"
for f in bin/java bin/keytool lib/rt.jar lib/security/cacerts LICENSE NOTICE ASSEMBLY_EXCEPTION THIRD_PARTY_README; do
    test -s "$root/$f" || { echo "Missing JRE file $f" >&2; exit 1; }
done
rm -rf "$root/man"
# The unversioned libjpeg.so exports JNI methods. It is not libjpeg.so.62.
arch="$root/lib/aarch64"
patchelf --replace-needed libfreetype.so libfreetype.so.6 "$arch/libfontmanager.so"
rm "$arch/libfreetype.so"
nm -D "$arch/libjpeg.so" | grep -q 'Java_com_sun_imageio_plugins_jpeg_'

# Install Fontconfig configuration and bundled DejaVu fallback fonts so
# AWT/Swing text rendering works on minimal Runtime 1 environments without
# /etc/fonts/fonts.conf.
mkdir -p "$root/conf/fonts" "$root/share/fonts/truetype/dejavu"
install -m 0644 /in/fonts.conf "$root/conf/fonts/fonts.conf"
for ttf in "$unpack"/usr/share/fonts/truetype/dejavu/*.ttf; do
    [ -f "$ttf" ] || continue
    install -m 0644 "$ttf" "$root/share/fonts/truetype/dejavu/$(basename "$ttf")"
done
[ -f "$root/share/fonts/truetype/dejavu/DejaVuSans.ttf" ] || { echo "Missing DejaVuSans.ttf" >&2; exit 1; }
[ -f "$root/share/fonts/truetype/dejavu/DejaVuSansMono.ttf" ] || { echo "Missing DejaVuSansMono.ttf" >&2; exit 1; }

# Preserve JLI executable discovery. PM supplies /lib/ld-linux-aarch64.so.1.
gcc -shared -fPIC -O2 -Wall -Wextra -Werror -s -ffile-prefix-map=/in/= \
    -Wl,-soname,libgizlet_java_env.so -o "$root/lib/libgizlet_java_env.so" /in/java_env.c -ldl
for tool in "$root"/bin/*; do
    readelf -h "$tool" | grep -q 'Machine:.*AArch64'
    patchelf --set-rpath '$ORIGIN/../lib/aarch64/jli:$ORIGIN/../lib/aarch64:$ORIGIN/../lib' "$tool"
    patchelf --add-needed libgizlet_java_env.so "$tool"
done

# Bundle ONLY the locked non-Runtime-1 shared libraries into lib/ and give
# every bundled ELF library DT_RUNPATH=$ORIGIN so sibling dependencies
# (e.g. libharfbuzz -> libgraphite2 and libXtst -> libXext + libXi) resolve cleanly regardless of mount path.
bundled_list=/tmp/bundled-libs.txt
: > "$bundled_list"
for src_dir in "$unpack/usr/lib/aarch64-linux-gnu" "$unpack/lib/aarch64-linux-gnu"; do
    [ -d "$src_dir" ] || continue
    for entry in "$src_dir"/lib*.so*; do
        [ -e "$entry" ] || [ -L "$entry" ] || continue
        base=$(basename "$entry")
        if [ -e "$root/lib/$base" ] || [ -L "$root/lib/$base" ]; then
            echo "ERROR: bundled library collides with JRE lib/$base" >&2
            exit 1
        fi
        if [ -L "$entry" ]; then
            link_target=$(readlink "$entry")
            case "$link_target" in
                /*|*/*)
                    link_target=$(basename "$link_target")
                    ;;
            esac
            ln -s "$link_target" "$root/lib/$base"
        else
            install -m 0644 "$entry" "$root/lib/$base"
            patchelf --set-rpath '$ORIGIN' "$root/lib/$base"
            printf '%s\n' "$base" >> "$bundled_list"
        fi
    done
done


# Keep Debian copyright files and the packaging license.
mkdir -p "$root/usr/share/doc"
for doc_dir in "$unpack"/usr/share/doc/*; do
    [ -e "$doc_dir" ] || continue
    pkg=$(basename "$doc_dir")
    if [ -f "$doc_dir/copyright" ]; then
        mkdir -p "$root/usr/share/doc/$pkg"
        install -m 0644 "$doc_dir/copyright" "$root/usr/share/doc/$pkg/copyright"
    fi
done
for notice in /in/notices/*; do
    [ -f "$notice" ] || continue
    pkg=$(basename "$notice")
    mkdir -p "$root/usr/share/doc/$pkg"
    install -m 0644 "$notice" "$root/usr/share/doc/$pkg/copyright"
done

mkdir -p "$root/usr/share/common-licenses"
for lic in GPL-2 LGPL-2.1; do
    install -m 0644 "/usr/share/common-licenses/$lic" "$root/usr/share/common-licenses/$lic"
done

python3 - "$root" <<'PY'
import pathlib, sys
root = pathlib.Path(sys.argv[1])
for item in root.rglob("*"):
    if item.is_symlink() and (item.readlink().is_absolute() or not item.resolve(strict=True).is_relative_to(root)):
        sys.exit(f"unsafe link: {item}")
for lib in ("libc.so*", "ld-linux*", "libstdc++*", "libgcc_s*", "libz.so*", "libfreetype.so*",
            "libpng*.so*", "libjpeg.so.*", "libEGL*", "libGLES*", "libGL.so*", "libgbm*",
            "libdrm*", "libgallium*", "libasound*", "libSDL*", "libX11.so*", "libxcb.so*"):
    if any(root.rglob(lib)):
        sys.exit(f"duplicate Runtime 1 component: {lib}")
PY

install -D -m 0644 /tmp/deb-meta.json "/out/$meta_out"
mkdir -p "$(dirname "/out/$out")"
epoch=$SOURCE_DATE_EPOCH
unset SOURCE_DATE_EPOCH
mksquashfs "$root" "/out/$out" -comp zstd -b 128K -Xcompression-level 15 -noappend -no-xattrs -all-root \
    -all-time "$epoch" -mkfs-time "$epoch" -no-progress -quiet
