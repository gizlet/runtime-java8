#!/bin/bash
set -euo pipefail
work=$(mktemp -d)
chmod 755 "$work"
root="$work/engine"
rt="$work/base"
home="$work/home"
mkdir -p "$rt" "$home"
unsquashfs -no-xattrs -q -no-progress -d "$root" "$1"
tar -xf "$2" -C "$rt"
cp "$3" "$work/probe.js"
chmod a+r "$work/probe.js"
chmod -R a+rX,a-w "$root" "$rt"
chown 20001:20001 "$home"
export LC_ALL=C
lib="$root/lib"
libs="$rt/lib:$lib/aarch64:$lib/aarch64/server:$lib/aarch64/jli:$lib"
loader="$rt/lib/ld-linux-aarch64.so.1"
for exe in "$root/bin/java" "$root/bin/jjs" "$root/bin/keytool"; do
    test -x "$exe"
    readelf -lW "$exe" | grep -Fq 'interpreter: /lib/ld-linux-aarch64.so.1'
done
# Check relocations, not just DT_NEEDED. A missing function may not affect -version.
audit() {
    local file=$1 preload=${2:-} result
    result=$(env -i LD_TRACE_LOADED_OBJECTS=1 LD_BIND_NOW=1 LD_WARN=1 LD_PRELOAD="$preload" \
        "$loader" --inhibit-cache --library-path "$libs" "$file" 2>&1) || {
        echo "$result" >&2
        return 1
    }
    if grep -E 'undefined symbol:|not found|cannot be preloaded' <<<"$result" >&2 ||
        grep ' => /' <<<"$result" |grep -Fv " => $work/" >&2; then
        echo "Unresolved relocation or host library in $file" >&2
        return 1
    fi
}
echo 'extern void missing_probe(void); void test(void) { missing_probe(); }' |
    gcc -x c -fPIC -shared -o "$work/missing.so" -
if audit "$work/missing.so" >"$work/negative" 2>&1; then
    echo "Unresolved symbol was accepted" >&2
    exit 1
fi
grep -Fq 'undefined symbol: missing_probe' "$work/negative"

native="$lib/aarch64"
jvm="$native/server/libjvm.so:$native/libjava.so"
checked=0
find "$root" -type f -print0 >"$work/files"
while IFS= read -r -d '' obj; do
    readelf -h "$obj" >/dev/null 2>&1 || continue
    readelf -h "$obj" |grep -q 'Machine:.*AArch64'
    case "${obj#"$root"/}" in
        lib/aarch64/libfontmanager.so)
            audit "$obj" "$jvm:$native/libawt_headless.so"
            audit "$obj" "$jvm:$native/libawt_xawt.so"
            ;;
        lib/aarch64/server/*|lib/aarch64/jli/*|lib/aarch64/libjava.so) audit "$obj" ;;
        lib/aarch64/*.so) audit "$obj" "$jvm" ;;
        *) audit "$obj" ;;
    esac
    checked=$((checked+1))
done < "$work/files"
test "$checked" -gt 20
echo "Verified relocations for $checked ELF files"
# Use a forky guest with the same interpreter as the fixture. PM bind-mounts
# this interpreter at /lib/ld-linux-aarch64.so.1 for the native Java 8 launcher.
cmp "$loader" /lib/ld-linux-aarch64.so.1
run() {
    setpriv --reuid=20001 --regid=20001 --clear-groups --no-new-privs \
        env -i HOME="$home" XDG_CACHE_HOME="$home/cache" JAVA_HOME="$root" \
        PATH="$root/bin:/usr/bin:/bin" LD_LIBRARY_PATH="$libs" "$@"
}
run "$root/bin/java" -version 2>&1 |tee "$work/version"
grep -Fq 'openjdk version "1.8.0_514"' "$work/version"
run "$root/bin/jjs" -J-Djava.awt.headless=true -J-Xmx128m "$work/probe.js" |tee "$work/output"
grep -Fxq 'JAVA8_SMOKE_OK' "$work/output"
test -s "$home/render.jpg"
test "$(stat -c %u "$home/render.jpg")" = 20001
