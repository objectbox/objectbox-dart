# FlatBuffers

This is a copy of the [FlatBuffers](https://github.com/google/flatbuffers) for Dart source code
(the `dart/lib` directory of the FlatBuffers repository). It is used instead of depending on the
[flat_buffers](https://pub.dev/packages/flat_buffers) package. So fixes can be included without
waiting for a new release of the package. And consumers of the ObjectBox packages that use 
FlatBuffers themselves aren't tied to that version.

Current version: `v26.12.11`

Do not modify these files. Instead, copy a different version using the
`tool/update-flatbuffers.sh` script:

1. Check out the desired FlatBuffers tag from https://github.com/google/flatbuffers into the
   `flatbuffers` directory next to this repository (`../flatbuffers`).
2. From the root of this repository, run `./tool/update-flatbuffers.sh`. It copies the sources,
   adds a header with `ignore_for_file` comments for lints of this package the sources do not pass,
   formats and analyzes them.
3. Update the version above.
4. Check the `show` list of the export in `objectbox/lib/internal.dart` (the types generated code
   uses) still works and run the generator and unit tests.

## Licensing

FlatBuffers is licensed under the Apache License, Version 2.0, see the [LICENSE](LICENSE) file.
