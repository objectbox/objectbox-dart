#!/usr/bin/env bash
. "$(dirname "$0")"/common.sh

if [[ "$#" -ne "2" ]]; then
  echo "usage: $0 <version> <commit hash>"
  echo "such as $0 1.2.3 0123456789abcdef0123456789abcdef01234567"
  echo "The commit hash is the full hash of the commit the version tag points to in the objectbox-swift-spm repository."
  exit 1
fi

version=$1
revision=$2

if [[ ! "$revision" =~ ^[0-9a-f]{40}$ ]]; then
  echo "Error: the commit hash must be a full (40 character) lowercase hex hash, got: $revision"
  exit 1
fi

echo "Setting ObjectBox Swift Package version: $version (revision $revision)"

# Swift Package files that use the version tag
versionExpr="s/objectbox-swift-spm.git\", exact: \"[^\"]*\"/objectbox-swift-spm.git\", exact: \"${version}\"/g"
update flutter_libs/ios/objectbox_flutter_libs/Package.swift "${versionExpr}"
update flutter_libs/macos/objectbox_flutter_libs/Package.swift "${versionExpr}"

# Swift Package files that use the commit hash (see notes in files), like
#   revision: "<hash>",  // <version>
#   revision: "<hash>")  // <version>
revisionExpr="s/revision: \"[^\"]*\"\([,)]\)\( *\)\/\/ .*$/revision: \"${revision}\"\1\2\/\/ ${version}/g"
update sync_flutter_libs/ios/objectbox_sync_flutter_libs/Package.swift "${revisionExpr}"
update sync_flutter_libs/macos/objectbox_sync_flutter_libs/Package.swift "${revisionExpr}"
update objectbox_mesh_sync/ios/objectbox_mesh_sync/Package.swift "${revisionExpr}"
update objectbox_mesh_sync/macos/objectbox_mesh_sync/Package.swift "${revisionExpr}"
# Manifests used by older Swift tools (without the Mesh Sync trait)
update objectbox_mesh_sync/ios/objectbox_mesh_sync/Package@swift-5.9.swift "${revisionExpr}"
update objectbox_mesh_sync/macos/objectbox_mesh_sync/Package@swift-5.9.swift "${revisionExpr}"
