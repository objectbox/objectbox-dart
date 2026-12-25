# ObjectBox generator for Dart/Flutter

[![pub package](https://img.shields.io/pub/v/objectbox_generator.svg)](https://pub.dev/packages/objectbox_generator)

This package provides code generation for the [ObjectBox Flutter Database](https://pub.dev/packages/objectbox).
[ObjectBox](https://objectbox.io/) is a high-performance Flutter database for fast local Dart object persistence,
fully ACID-compliant, with a highly efficient out-of-the-box Data Sync.

See package [objectbox](https://pub.dev/packages/objectbox) for more details and information how to use it. 

## Configure the generator with build.yaml

This package adds two builders to `build_runner`. Use these names to configure them in a
`build.yaml` file next to the `pubspec.yaml` file of your project:

- `objectbox_generator:resolver` scans each Dart file for entity classes.
- `objectbox_generator:generator` creates `objectbox.g.dart` and `objectbox-model.json` from the
  results.

See the [build_config package](https://pub.dev/packages/build_config) for details about
`build.yaml`.

### Limit the files to scan

By default, all Dart files in `lib` and `test` are scanned. To scan only some files, set
`generate_for` for the resolver (not for the generator, then no code is generated):

```yaml
targets:
  $default:
    builders:
      objectbox_generator:resolver:
        generate_for:
          - lib/models/**.dart
```

**Make sure to include all files that contain entities**, also those in `test`. For an entity in a
`part` file, include the file with the `part` directive. An entity that is not found is removed from
the generated code and the model file, like when deleting its class. When your app then opens an
existing database, all stored objects of that entity are deleted.

### Use with freezed

If your entities are [freezed](https://pub.dev/packages/freezed) classes, freezed must run before
the ObjectBox resolver. Otherwise, these entities are not found (see the warning above). If there
are no other entities, `objectbox.g.dart` is not created.

```yaml
global_options:
  freezed:freezed:
    runs_before:
      - objectbox_generator:resolver
```

### Resolve conflicting outputs

Generators like [json_serializable](https://pub.dev/packages/json_serializable) or
[retrofit_generator](https://pub.dev/packages/retrofit_generator) create a `<name>.g.dart` file for
a `<name>.dart` file. So if your project has a `lib/objectbox.dart` file, the build fails as they
and ObjectBox may both create `lib/objectbox.g.dart`:

```text
Builders source_gen:combining_builder and objectbox_generator:generator outputs collide: ...
```

To resolve this, rename `lib/objectbox.dart`. Or, if only ObjectBox needs to generate code for it,
exclude it from the other builder:

```yaml
targets:
  $default:
    builders:
      source_gen:combining_builder:
        generate_for:
          exclude:
            - lib/objectbox.dart
```

If `output_dir` is set for ObjectBox in `pubspec.yaml`, this applies to the `objectbox.dart` file in
that directory instead.
