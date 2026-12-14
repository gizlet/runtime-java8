# gizlet/runtime-java8

A mount-only ARM64 Java 8 JRE for legacy PortMaster applications on Gizlet OS.
It uses Eclipse Temurin OpenJDK **8u514-b01** with HotSpot. It can be installed
alongside [runtime-java](https://github.com/gizlet/runtime-java), whose default
launcher stays on Java 21. Apps that need only one version should declare only
that runtime. No games or user profiles are part of this repository.

## Using it

Declare the dependency in the package section of a Schema 3 app.

```toml
runner = "github.com/gizlet/runtime-pm"
runtimes = ["github.com/gizlet/runtime-java8"]
```

The mount is a JRE, with main tools under `bin`. The aliases are
`jre8.squashfs`, `zulu8.squashfs` and the historical
`zulu8.86.0.25-ca-jdk8.0.452-linux.squashfs`. The last name preserves a port
convention. This package does not include a Java compiler.

Use Gizlet OS 0.11.9 or later and PM 0.1.3 or later for native UTF-8 paths.
PM mounts the Runtime 1 interpreter at `/lib/ld-linux-aarch64.so.1`. Launch Java
directly so JLI can locate its own installation via the executable path.

```sh
export JAVA_HOME=/run/pm/runtimes/jre8.squashfs
export PATH="$JAVA_HOME/bin:$PATH"
export LD_LIBRARY_PATH="$GIZLET_RUNTIME_1/lib:$JAVA_HOME/lib/aarch64:$JAVA_HOME/lib/aarch64/server:$JAVA_HOME/lib:$LD_LIBRARY_PATH"
exec "$JAVA_HOME/bin/java" -jar app.jar
```

## Build, test and sources

- `runtime/temurin.json` pins the binary and corresponding source archives of the same release. The Bazel module fetches the JRE and the source collector verifies the source archive.
- `runtime/package_java.sh` stages the JRE, DejaVu fonts and the required X11 and fontconfig support libraries from the Debian forky snapshot. It retains the Java JPEG JNI codec and links font rendering to Runtime 1 FreeType.
- `runtime/smoke_java.sh` checks every ELF for unresolved relocations and library paths against the Runtime 1 fixture. Under UID 20001 with no new privileges, `runtime/smoke.js` uses the built-in Java 8 scripting host to verify the legacy class loader, AWT rendering, JPEG readback and a child JVM.
- Run `scripts/dev.sh test`, `scripts/dev.sh package`, `scripts/dev.sh smoke` and `scripts/dev.sh sources` in that order, or run `scripts/ci.sh` with Python 3.11+, Bazelisk and the Gizlet Linux namespace or Apple Silicon libkrun build environment.

Packaging code is MIT licensed, derived from gizlet/runtime-java. Upstream notices,
including OpenJDK licensing and the assembly exception, ship inside the runtime.
Each release includes its notice and corresponding source tar alongside the GZL.
