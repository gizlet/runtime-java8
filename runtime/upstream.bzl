"""Load the binary pin shared by the Bazel package and release notices."""

load("@gizlet_os//third_party:pinned_files.bzl", "pinned_files")

def _temurin_impl(ctx):
    pin = json.decode(ctx.read(Label("//runtime:temurin.json")))["binary"]
    pinned_files(
        name = "java8_dist",
        files = {"temurin8.tar.gz": [pin["url"], pin["sha256"]]},
    )
    return ctx.extension_metadata(reproducible = True)

temurin = module_extension(implementation = _temurin_impl)
