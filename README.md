# gizlet/runtime-java8

A support-only ARM64 Java 8 JRE for legacy PortMaster applications on Gizlet OS.
It uses Eclipse Temurin OpenJDK **8u514-b01** with HotSpot. It has no `entry`, so
apps declare it in `runtimes` and never as `runner`. It can be installed
alongside [runtime-java](https://github.com/gizlet/runtime-java), which ships
Java 21. Apps that need only one version should declare only that runtime. No
games or user profiles are part of this repository. Requires Gizlet OS 0.11.9 or
later.

## Using it

Declare the dependency in the package section of a Schema 3 app, usually a port
with its own native launcher (see the
[porting guide](https://github.com/gizlet/skill/blob/main/skills/gizlet-dev/references/porting.md)).

```toml
runtimes = ["github.com/gizlet/runtime-java8"]
```

Gizlet OS mounts the runtime read-only and lists its `id`, `mount_names` and
mount `path` in `GIZLET_RUNTIMES_JSON`. The mount is a JRE, with main tools under
`bin`. It does not include a Java compiler. The mount names are
`jre8.squashfs`, `zulu8.squashfs` and
`zulu8.86.0.25-ca-jdk8.0.452-linux.squashfs`. The last name preserves a port
convention.

Existing packages that use the frozen
[runtime-pm](https://github.com/gizlet/runtime-pm) runner see the runtime as
`/run/pm/runtimes/<mount_name>`. New ports must not depend on runtime-pm.

The `bin` tools use `/lib/ld-linux-aarch64.so.1` as their interpreter, and it
must be the Runtime 1 loader. runtime-pm bind-mounts it there; any other
launcher has to provide the same. Put
`$GIZLET_RUNTIME_1/lib` first on `LD_LIBRARY_PATH` and run `bin/java` directly,
so JLI finds its installation from the executable path.

```sh
# JAVA_HOME is the runtime's "path" in $GIZLET_RUNTIMES_JSON
# (/run/pm/runtimes/jre8.squashfs in a runtime-pm package).
export PATH="$JAVA_HOME/bin:$PATH"
export LD_LIBRARY_PATH="$GIZLET_RUNTIME_1/lib:$JAVA_HOME/lib/aarch64:$JAVA_HOME/lib/aarch64/server:$JAVA_HOME/lib:$LD_LIBRARY_PATH"
exec "$JAVA_HOME/bin/java" -jar app.jar
```

## What `runtime.sqfs` contains

- The Temurin JRE (`bin`, `lib`, `rt.jar`, `cacerts`), without man pages. The JRE's `LICENSE`, `NOTICE`, `ASSEMBLY_EXCEPTION` and `THIRD_PARTY_README` are at the root.
- DejaVu fonts under `share/fonts` and `conf/fonts/fonts.conf`. Each `bin` tool loads `lib/libgizlet_java_env.so`, which sets `FONTCONFIG_FILE` to that file unless the caller already set it.
- Fontconfig and the X11 extension libraries (`libXext`, `libXi`, `libXrender`, `libXtst`) in `lib`, locked in `debian/forky-jre`. Everything else, FreeType included, comes from Runtime 1.
- Debian copyright files under `usr/share/doc`.

Invariants for contributors: [AGENTS.md](AGENTS.md).

## Build, test and sources

- `runtime/temurin.json` pins the binary and corresponding source archives of the same release. The Bazel module fetches the JRE and the source collector verifies the source archive.
- `runtime/package_java.sh` stages the JRE, DejaVu fonts and the required X11 and fontconfig support libraries from the Debian forky snapshot. It retains the Java JPEG JNI codec and links font rendering to Runtime 1 FreeType.
- `runtime/smoke_java.sh` checks every ELF for unresolved relocations and library paths against the Runtime 1 fixture. Under UID 20001 with no new privileges, `runtime/smoke.js` uses the built-in Java 8 scripting host to verify the legacy class loader, AWT rendering, JPEG readback and a child JVM.
- Run `scripts/dev.sh test`, `scripts/dev.sh package`, `scripts/dev.sh smoke` and `scripts/dev.sh sources` in that order, or run `scripts/ci.sh` with Python 3.11+, Bazelisk and the Gizlet Linux namespace or Apple Silicon libkrun build environment.

Packaging code is MIT licensed, derived from gizlet/runtime-java. Upstream notices,
including OpenJDK licensing and the assembly exception, ship inside the runtime.
Each release includes its notice and corresponding source tar alongside the GZL.
