#!/usr/bin/env bash
. "$(dirname "$0")"/common.sh

# Copies the FlatBuffers Dart implementation into the objectbox package.
# See objectbox/lib/src/flatbuffers/README.md for details.
#
# Expects the FlatBuffers repository checked out at the desired tag in the
# `flatbuffers` directory next to this repository (`../flatbuffers`).

cd "$root"

flatbuffersDir="../flatbuffers"
src="${flatbuffersDir}/dart"
dest="objectbox/lib/src/flatbuffers"

if [[ ! -d "${src}/lib" ]]; then
  echo "Error: FlatBuffers Dart sources not found in ${src}/lib"
  exit 1
fi

if version=$(git -C "${flatbuffersDir}" describe --tags --exact-match 2>/dev/null); then
  echo "FlatBuffers version: ${version}"
else
  version=$(git -C "${flatbuffersDir}" describe --tags)
  echo "WARNING: FlatBuffers is not checked out at a tag, using ${version}"
fi

# Lints of the analysis options of the objectbox package the FlatBuffers sources
# do not pass. Note: excluding the directory in analysis_options.yaml does not
# work as pana ignores that.
ignoredLints="public_member_api_docs, constant_identifier_names, prefer_expression_function_bodies, use_super_parameters, unused_element, unnecessary_cast, prefer_interpolation_to_compose_strings, deprecated_member_use_from_same_package, avoid_positional_boolean_parameters"

echo "Removing previous sources from ${dest}"
rm -f "${dest}"/*.dart "${dest}"/src/*.dart "${dest}"/LICENSE
mkdir -p "${dest}/src"

echo "Copying FlatBuffers Dart sources"
cp -v "${src}"/lib/*.dart "${dest}/"
cp -v "${src}"/lib/src/*.dart "${dest}/src/"
cp -v "${src}/LICENSE" "${dest}/"

echo "Adding header and normalizing line endings"
for file in "${dest}"/*.dart "${dest}"/src/*.dart; do
  echo "Processing ${file}"
  {
    echo "// Copied from FlatBuffers ${version} (https://github.com/google/flatbuffers/tree/${version}/dart),"
    echo "// do not modify. To update, see README.md of the objectbox/lib/src/flatbuffers directory."
    echo "// ignore_for_file: ${ignoredLints}"
    echo
    $sed 's/\r$//' "${file}"
  } >"${file}.tmp"
  mv "${file}.tmp" "${file}"
done
$sed -i 's/\r$//' "${dest}/LICENSE"

echo "Formatting"
dart format "${dest}"

echo "Analyzing"
(cd objectbox && dart analyze lib/src/flatbuffers)

echo
echo "Done. Update the version in ${dest}/README.md to ${version}."
