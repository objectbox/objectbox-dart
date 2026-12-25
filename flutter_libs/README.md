# ObjectBox database libraries for Flutter

[![pub package](https://img.shields.io/pub/v/objectbox_flutter_libs.svg)](https://pub.dev/packages/objectbox_flutter_libs)

This package provides the native [ObjectBox](https://objectbox.io/) database library as a Flutter plugin for supported platforms.
You should add this package as a dependency when using [ObjectBox](https://pub.dev/packages/objectbox) with Flutter.

See package [objectbox](https://pub.dev/packages/objectbox) for more details and information how to use it. 

## Offline builds for Linux and Windows

When building a Linux or Windows app, CMake downloads the ObjectBox database library from the
[objectbox-c releases](https://github.com/objectbox/objectbox-c/releases). To build without network
access (for example on an air-gapped machine or in a Flatpak or Nix sandbox), download the library
ahead of time and point CMake to it. This only covers the ObjectBox library: also get all packages
(`flutter pub get`) and Flutter build artifacts (`flutter precache`) ahead of time.

1. Get the required version: run `flutter pub get` in your app, then look for `OBJECTBOX_VERSION` in
   `linux/flutter/ephemeral/.plugin_symlinks/<package>/linux/CMakeLists.txt` (on Windows, replace
   both `linux` directories with `windows`). The package is either `objectbox_flutter_libs` or
   `objectbox_sync_flutter_libs`.

2. From the release with that version, download the archive for your package, platform and
   architecture (for example `x64`):

   | Package                       | Linux                                | Windows                             |
   |-------------------------------|--------------------------------------|-------------------------------------|
   | `objectbox_flutter_libs`      | `objectbox-linux-<arch>.tar.gz`      | `objectbox-windows-<arch>.zip`      |
   | `objectbox_sync_flutter_libs` | `objectbox-sync-linux-<arch>.tar.gz` | `objectbox-sync-windows-<arch>.zip` |

3. Extract it, for example to `linux/objectbox` or `windows/objectbox` in your app. This directory
   must then contain `lib/libobjectbox.so` (Linux) or `lib/objectbox.dll` and `lib/objectbox.lib`
   (Windows).

4. In `linux/CMakeLists.txt` or `windows/CMakeLists.txt` of your app, add this **before** the line
   `include(flutter/generated_plugins.cmake)`:

   ```cmake
   set(FETCHCONTENT_SOURCE_DIR_OBJECTBOX-DOWNLOAD "${CMAKE_CURRENT_SOURCE_DIR}/objectbox")
   ```

This sets a [CMake variable](https://cmake.org/cmake/help/latest/module/FetchContent.html#variable:FETCHCONTENT_SOURCE_DIR_%3CuppercaseName%3E)
and requires an absolute path with forward slashes, also on Windows. To set the path from outside
the project, for example when packaging an app, use an environment variable of your choice like
`"$ENV{OBJECTBOX_DIR}"` instead. If it is not set, the library is downloaded as usual.

If the name of the CMake variable has a typo, CMake ignores it and still tries to download the
library. To check your library is used, run `flutter clean`, build again and look for
`FETCHCONTENT_SOURCE_DIR_OBJECTBOX-DOWNLOAD` in `build/linux/x64/release/CMakeCache.txt` or
`build/windows/x64/CMakeCache.txt`. It should be set to your path and not be empty.

**When updating this package, also update the library.** The build does not check its version. If
the library is too old, using ObjectBox throws an `UnsupportedError` when running the app.

To download the library again, remove the added line and run `flutter clean`. Otherwise, CMake keeps
using the previous path.
