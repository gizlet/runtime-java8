# Java 8 runtime

Use the pinned ARM64 JRE and corresponding source from the same Temurin release.
Update both digests in runtime/temurin.json, verify the matching version in
the package and smoke scripts, and include the license and source archive in
releases. Keep this a mount-only Schema 3 PM runtime. Do not add aliases for
other Java versions, duplicate Runtime 1 libraries or bundle application files.
Validate changes with scripts/ci.sh. Retain the UID 20001 smoke test and keep
the Debian forky build snapshot aligned with Gizlet OS.
