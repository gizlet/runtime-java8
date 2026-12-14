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
for obj in "$root"/bin/* "$lib"/*.so* "$lib"/aarch64/*.so "$lib"/aarch64/{server,jli}/*.so; do
    test -f "$obj"
    [[ ! -L "$obj" ]] || continue
    result=$("$loader" --inhibit-cache --library-path "$libs" --list "$obj")
    if grep -q 'not found' <<<"$result" || grep ' => /' <<<"$result" |grep -Fv " => $work/"; then
        echo "Unexpected dependency for $obj" >&2
        exit 1
    fi
done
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
