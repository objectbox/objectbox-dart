# Updating the C API bindings and libraries

It's important that the generated Dart C bindings have APIs matching the included C libraries. 
Dart won't error on C function signature mismatch, leading to obscure memory bugs.

## C libraries

For each:

- Update versions below
- Run update script
- Add [CHANGELOG](../objectbox/CHANGELOG.md) entry
- Commit changes

### Desktop, Scripts

Uses GitHub release artifacts of [ObjectBox C](https://github.com/objectbox/objectbox-c).

For Dart Native and unit tests ([install.sh](../install.sh)),
for the binding update script (see below) and
for Flutter (`flutter_libs` and `sync_flutter_libs` plugins) on Linux and Windows:

```bash
./tool/set-c-version.sh 6.0.0-rc2
```

```text
* Update ObjectBox database for Flutter Linux/Windows, Dart Native apps to [6.0.0-rc2-2026-12-20](https://github.com/objectbox/objectbox-c/releases/tag/v6.0.0-rc2).
```

```text
Update C library [6.0.0-rc -> 6.0.0-rc2]

Includes database version 6.0.0-rc2-2026-12-20
```

### Android

The Flutter plugins use the Maven artifacts:

- `objectbox-android-db` ([releases](https://central.sonatype.com/artifact/io.objectbox/objectbox-android-db/versions))
- `objectbox-sync-android-db` ([releases](https://central.sonatype.com/artifact/io.objectbox/objectbox-sync-android-db/versions))

The relations example and integration test app includes a variant with Admin:

- `objectbox-android-db-admin` ([releases](https://central.sonatype.com/artifact/io.objectbox/objectbox-android-db-admin/versions))

The Flutter Sync plugin also uses the Android mesh sync artifact:

- `objectbox-meshsync-android` ([releases](https://central.sonatype.com/artifact/io.objectbox/objectbox-meshsync-android/versions))`

To change to a different version:

```bash
./tool/set-android-version.sh 6.0.0-rc.2
```

```text
* Update ObjectBox database for Flutter Android apps to `6.0.0-rc2-2026-12-20`.  
  If your project is [using Admin](https://docs.objectbox.io/data-browser#admin-for-android), make sure to update to `io.objectbox:objectbox-sync-android-db-admin:6.0.0-rc.2` in `android/app/build.gradle.kts` or `android/app/build.gradle`.
```

```text
Update Android library [6.0.0-rc -> 6.0.0-rc.2]

Includes C API 6.0.0 and database 6.0.0-rc2-2026-12-20
```

Note: the embedded C API and ObjectBox version can be looked up
from the relevant objectbox repository release tag (like `java-4.1.0`).

### Apple OSs

Uses the ObjectBox Swift Package and CocoaPod (regular and `-sync` version).

For the Flutter plugins on iOS/macOS.

[View Swift Package releases](https://github.com/objectbox/objectbox-swift-spm/releases)

[View CocoaPod releases](https://github.com/objectbox/objectbox-swift/releases)

Pass the Swift Package version tag and the commit it points to:

```bash
./tool/set-swift-version.sh 6.0.0-rc.2 8c87a178b847bc2b076528483afc59d5167f1934
```

```text
* Update ObjectBox database for Flutter iOS/macOS apps using Swift Package Manager to `6.0.0-rc2-2026-12-20`.
```

```text
Update ObjectBox Swift Package [6.0.0-rc -> 6.0.0-rc.2]

Includes C API 6.0.0 and database 6.0.0-rc2-2026-12-20
```

Note: the embedded C API and ObjectBox version can be looked up 
from the objectbox-swift release tag (like `v4.1.0`) and 
the objectbox commit it points to (see `external/objectbox`).

## Dart C API bindings

To download the C library header files and generate bindings with ffigen (requires LLVM libraries,
see [ffigen docs](https://pub.dev/packages/ffigen#requirements)
and the ffigen configuration in [ffigen.dart](../objectbox/tool/ffigen.dart)):

```bash
./tool/update-c-binding.sh
```

The script downloads the header files from the GitHub release tag of the C library version set in
the script. If the header files are not available there yet (e.g. for an unreleased version),
manually copy them (`objectbox.h`, `objectbox-dart.h`, `objectbox-sync.h` from the `include`
directory of the C library sources) to [bindings](../objectbox/lib/src/native/bindings) and skip
the download:

```bash
./tool/update-c-binding.sh --skip-download
```

Then manually:

- Copy/update enums that need to be exposed to users
  from [objectbox_c.dart](../objectbox/lib/src/native/bindings/objectbox_c.dart) 
  to [enums.dart](../objectbox/lib/src/modelinfo/enums.dart).
- Check the changed files, make any required changes in the Dart library (like method signature changes).
- ⚠️ Update minimum C API and core version and notes as needed in [bindings.dart](../objectbox/lib/src/native/bindings/bindings.dart).
- Commit as

```text
Update C API (headers from C release 6.0.0-rc2)
```
