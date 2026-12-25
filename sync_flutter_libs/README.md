# ObjectBox database (with [Sync](https://objectbox.io/sync)) libraries for Flutter

[![pub package](https://img.shields.io/pub/v/objectbox_sync_flutter_libs.svg)](https://pub.dev/packages/objectbox_sync_flutter_libs)

This package provides the native ObjectBox database library, with the [Sync](https://objectbox.io/sync) 
client included, as a Flutter plugin for supported platforms.
Check the [Sync docs](https://sync.objectbox.io/) for more details.
You should add this package as a dependency when using [ObjectBox](https://pub.dev/packages/objectbox) with Flutter.

See package [objectbox](https://pub.dev/packages/objectbox) for more details and
information how to use it.

To build a Linux or Windows app without network access, see
[Offline builds for Linux and Windows](https://github.com/objectbox/objectbox-dart/tree/main/flutter_libs#offline-builds-for-linux-and-windows).

## Mesh Sync

To use [Mesh Sync](https://sync.objectbox.io/mesh-sync) (peer-to-peer) in a Flutter Android, iOS
or macOS app, use the [objectbox_mesh_sync](https://pub.dev/packages/objectbox_mesh_sync) package
instead (it depends on this package). It is a separate package as its network transport (based on
Google Nearby Connections) adds dependencies that apps not using Mesh Sync should not need to
include.
