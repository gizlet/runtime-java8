#!/usr/bin/env python3
"""Generate notices from the same pins used by the build."""
from pathlib import Path
import sys, json

project, version, output = sys.argv[1:]
root=Path(project)
jre=json.loads((root/'runtime/temurin.json').read_text())
debs=json.loads((root/'debian/forky-jre/packages.lock.json').read_text())
pins=json.loads((root/'debian/forky-jre/sources.lock.json').read_text())
lines=[
    f'# OpenJDK 8 for Gizlet OS · {version}',
    '',
    f"Eclipse Temurin {jre['tag']} is supplied under GPLv2 with the Classpath Exception.",
    "See LICENSE, ASSEMBLY_EXCEPTION, THIRD_PARTY_README and NOTICE at the root of runtime.sqfs.",
    "The repackaged runtime uses Runtime 1 FreeType, the original OpenJDK JNI JPEG codec,",
    "a relocatable fontconfig helper and per-tool library search paths.",
    '',
    'Binary: '+jre['binary']['url'],
    'Source: '+jre['source']['url'],
    '',
    f"Debian {debs['suite']} ARM64 snapshot {debs['snapshot']}. Each package has a copyright",
    "file at usr/share/doc/<package>/copyright inside the image.",
    '',
]
for item in debs['packages']:
    name=item['name']
    lines.append(f"- {name} {item['version']} ({pins['binary_to_source'][name]})")
lines += [
    '',
    'Packaging code is MIT licensed. See LICENSE in the outer .gzl.',
    f'Corresponding sources and build scripts are in io.gizlet.runtime-java8-{version}-source.tar',
    f'at https://github.com/gizlet/runtime-java8/releases/tag/v{version}.',
]
Path(output).write_text('\n'.join(lines)+'\n')
