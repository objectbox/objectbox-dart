import 'dart:io';

import 'package:build_test/build_test.dart';
import 'package:logging/logging.dart';
import 'package:objectbox/internal.dart';
import 'package:objectbox/objectbox.dart' show PropertyType;
import 'package:objectbox_generator/src/builder_dirs.dart';
import 'package:objectbox_generator/src/code_builder.dart';
import 'package:objectbox_generator/src/code_chunks.dart';
import 'package:objectbox_generator/src/config.dart';
import 'package:path/path.dart' as path;
import 'package:pubspec_parse/pubspec_parse.dart';
import 'package:source_gen/source_gen.dart';
import 'package:test/test.dart';

import 'generator_test_env.dart';

String sourceFile(String withContent) => '''
      library example;
      import 'package:objectbox/objectbox.dart';

      $withContent
      ''';

String entity({
  String withName = 'Example',
  bool sync = false,
  String withBody = '',
}) => '''
      @Entity()
      ${sync ? '@Sync()' : ''}
      class $withName {
        @Id()
        int id = 0;

        $withBody
      }
      ''';

Future<void> expectGeneratorThrows(
  String source,
  String expectedMessagePart,
) async {
  final testEnv = GeneratorTestEnv();
  final result = await testEnv.run(source, ignoreOutput: true);

  expect(result.builderResult.succeeded, false);
  expect(
    result.logs,
    contains(
      isA<LogRecord>()
          .having((r) => r.level, 'level', Level.SEVERE)
          .having((r) => r.message, 'message', contains(expectedMessagePart)),
    ),
  );
}

void main() {
  // lib/$lib$ is a placeholder file of build_runner, it's one of the two
  // input files used by CodeBuilder.
  final inputPathLib = 'lib/\$lib\$';

  group('getRootDir and getOutDir', () {
    test('lib', () async {
      final builderDirs = BuilderDirs(inputPathLib, Config());
      expect(builderDirs.root, equals('lib'));
      expect(builderDirs.out, equals('lib'));
    });

    test('test', () async {
      // test/$test$ is a placeholder file of build_runner, it's the other one
      // of the two input files used by CodeBuilder.
      final inputPathTest = 'test/\$test\$';
      final builderDirs = BuilderDirs(inputPathTest, Config());
      expect(builderDirs.root, equals('test'));
      expect(builderDirs.out, equals('test'));
    });

    test('not supported', () {
      // For completeness, test an unsupported input file path.
      // Currently, CodeBuilder (and therefore BuilderDirs) never gets called
      // with one as its buildExtensions restricts it to the special placeholder
      // files $lib$ and $test$ (see tests above).
      final customPath = 'lib/custom/custom.dart';
      expect(
        () => BuilderDirs(customPath, Config()),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'Is not lib or test directory: "lib${Platform.pathSeparator}custom"',
          ),
        ),
      );
    });

    test('out dir with redundant slash', () {
      final builderDirs = BuilderDirs(inputPathLib, Config(outDirLib: '/'));
      expect(builderDirs.root, equals('lib'));
      expect(builderDirs.out, equals(path.normalize('lib')));
    });

    test('out dir not in root dir', () {
      final builderDirs = BuilderDirs(
        inputPathLib,
        Config(outDirLib: '../sibling'),
      );
      expect(builderDirs.root, equals('lib'));
      expect(builderDirs.out, equals(path.normalize('sibling')));
    });

    test('out dir below root dir', () {
      final builderDirs = BuilderDirs(
        inputPathLib,
        Config(outDirLib: 'below/root'),
      );
      expect(builderDirs.root, equals('lib'));
      expect(builderDirs.out, equals(path.normalize('lib/below/root')));
    });
  });

  group('getPrefixFor', () {
    test('out dir is root dir', () {
      expect(
        CodeBuilder.getPrefixFor(BuilderDirs(inputPathLib, Config())),
        equals(''),
      );
    });

    test('out dir redundant slash', () {
      expect(
        CodeBuilder.getPrefixFor(
          BuilderDirs(inputPathLib, Config(outDirLib: '/')),
        ),
        equals(''),
      );
      expect(
        CodeBuilder.getPrefixFor(
          BuilderDirs(inputPathLib, Config(outDirLib: '//below/')),
        ),
        equals('../'),
      );
    });

    test('out dir not in root dir', () {
      expect(
        () => CodeBuilder.getPrefixFor(
          BuilderDirs(inputPathLib, Config(outDirLib: '../sibling')),
        ),
        throwsA(
          predicate(
            (e) =>
                e is InvalidGenerationSourceError &&
                e.message.contains(
                  "is not a subdirectory of the source directory",
                ),
          ),
        ),
      );

      expect(
        () => CodeBuilder.getPrefixFor(
          BuilderDirs(inputPathLib, Config(outDirLib: '../../above')),
        ),
        throwsA(
          predicate(
            (e) =>
                e is InvalidGenerationSourceError &&
                e.message.contains(
                  "is not a subdirectory of the source directory",
                ),
          ),
        ),
      );
    });

    test('out dir below root dir', () {
      expect(
        CodeBuilder.getPrefixFor(
          BuilderDirs(inputPathLib, Config(outDirLib: 'below')),
        ),
        equals('../'),
      );
      expect(
        CodeBuilder.getPrefixFor(
          BuilderDirs(inputPathLib, Config(outDirLib: 'below/lower')),
        ),
        equals('../../'),
      );
    });
  });

  /// Major testing is still done with the code in generator/integration-tests,
  /// but using testBuilder from build_test is a replacement which allows
  /// debugging. Future code generator tests should probably use it.
  group('code generator', () {
    test('simple entity', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          // implicit PropertyType.bool
          bool? tBool;
          
          // implicitly determined types
          String? tString;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      // Assert final model created by generator
      expect(testEnv.model.entities.length, 1);
      final exampleEntity = testEnv.model.entities[0];
      expect(exampleEntity.name, "Example");
      expect(exampleEntity.flags, 0);
      expect(
        exampleEntity.findPropertyByName("tBool")!.type,
        OBXPropertyType.Bool,
      );
      expect(
        exampleEntity.findPropertyByName("tString")!.type,
        OBXPropertyType.String,
      );
    });

    test('index on unsupported type errors', () async {
      testUnsupportedIndex(String unsupportedField) async {
        final source = sourceFile(entity(withBody: unsupportedField));

        await expectGeneratorThrows(source, '@Index/@Unique is not supported');
      }

      // floating point types
      await testUnsupportedIndex('''
      @Property(type: PropertyType.float)
      @Index()
      double? tFloat;
      ''');
      await testUnsupportedIndex('''
      @Index()
      double? tDouble;
      ''');

      // vector types
      await testUnsupportedIndex('''
      @Property(type: PropertyType.byteVector)
      @Index()
      List<int>? tByteList;
      ''');
      await testUnsupportedIndex('''
      @Property(type: PropertyType.charVector)
      @Index()
      List<int>? tCharList;
      ''');
      await testUnsupportedIndex('''
      @Property(type: PropertyType.shortVector)
      @Index()
      List<int>? tShortList;
      ''');
      await testUnsupportedIndex('''
      @Property(type: PropertyType.intVector)
      @Index()
      List<int>? tIntList;
      ''');
      await testUnsupportedIndex('''
      @Index()
      List<int>? tLongList;
      ''');
      await testUnsupportedIndex('''
      @Property(type: PropertyType.floatVector)
      @Index()
      List<double>? tFloatList;
      ''');
      await testUnsupportedIndex('''
      @Index()
      List<double>? tDoubleList;
      ''');
      await testUnsupportedIndex('''
      @Index()
      List<String>? tStrings;
      ''');
    });

    test('Plain DateTime warning', () async {
      // Using default type for DateTime (not recommended, but supported)
      final source = sourceFile(
        entity(
          withBody: r'''
          DateTime? warnsForThis;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      final result = await testEnv.run(source);

      expect(
        result.logs,
        contains(
          isA<LogRecord>()
              .having((r) => r.level, 'level', Level.WARNING)
              .having(
                (r) => r.message,
                'message',
                contains(
                  "DateTime property 'warnsForThis' in entity 'Example' is stored in UTC using millisecond precision",
                ),
              ),
        ),
      );

      // Assert the entity was still successfully created with the DateTime field
      expect(testEnv.model.entities.length, 1);
      final exampleEntity = testEnv.model.entities[0];
      expect(
        exampleEntity.findPropertyByName('warnsForThis')!.type,
        OBXPropertyType.Date,
      );
    });

    test('Finds backlink source if type is unique', () async {
      // Name related classes to be lexically before Example so they are
      // processed first.
      final source = sourceFile('''
        ${entity(withBody: r'''
          final relA = ToMany<A>();
          final relB = ToOne<B>();
        ''')}
        
        ${entity(withName: 'A', withBody: r'''
          @Backlink()
          final backRel = ToMany<Example>();
        ''')}
        
        ${entity(withName: 'B', withBody: r'''
          @Backlink()
          final backRel = ToMany<Example>();
        ''')}
      ''');

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      final entityA = testEnv.model.findEntityByName('A')!;
      var backlinkSourceA = entityA.backlinks.first.source;
      expect(backlinkSourceA, isA<BacklinkSourceRelation>());
      expect((backlinkSourceA as BacklinkSourceRelation).srcRel.name, 'relA');

      final entityB = testEnv.model.findEntityByName('B')!;
      var backlinkSourceB = entityB.backlinks.first.source;
      expect(backlinkSourceB, isA<BacklinkSourceProperty>());
      expect(
        (backlinkSourceB as BacklinkSourceProperty).srcProp.relationField,
        'relB',
      );
    });

    test('Errors if backlink source is not unique', () async {
      final source = sourceFile('''
        ${entity(withBody: r'''
          final relA1 = ToOne<A>();
          final relA2 = ToOne<A>();
          final relA3 = ToMany<A>();
        ''')}
        
        ${entity(withName: 'A', withBody: r'''
          @Backlink()
          final backRel = ToMany<Example>();
        ''')}
      ''');

      await expectGeneratorThrows(
        source,
        'Can\'t determine backlink source for "A.backRel"',
      );
    });

    test('Errors if backlink source does not exist', () async {
      final source = sourceFile('''
        ${entity()}
        
        ${entity(withName: 'A', withBody: r'''
          @Backlink()
          final backRel = ToMany<Example>();
        ''')}
      ''');

      await expectGeneratorThrows(
        source,
        'Failed to find backlink source for "A.backRel" in "Example"',
      );
    });

    test(
      'Does not pick implicit backlink source if explicit one does not exist',
      () async {
        final source = sourceFile('''
          ${entity(withBody: r'''
            final relA1 = ToOne<A>();
            final relA2 = ToMany<A>();
          ''')}
          
          ${entity(withName: 'A', withBody: r'''
            @Backlink('doesnotexist')
            final backRel = ToMany<Example>();
          ''')}
        ''');

        await expectGeneratorThrows(
          source,
          'Failed to find backlink source for "A.backRel" in "Example"',
        );
      },
    );

    test('@TargetIdProperty ToOne annotation', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @TargetIdProperty('customerRef')
          final customer = ToOne<Example>();
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      final exampleEntity = testEnv.model.entities[0];
      expect(exampleEntity.findPropertyByName('customerId'), isNull);
      final renamedRelationProperty = exampleEntity.findPropertyByName(
        'customerRef',
      );
      expect(renamedRelationProperty, isNotNull);
      expect(renamedRelationProperty!.type, OBXPropertyType.Relation);
    });

    test('Explicit backlink to renamed ToOne target ID property', () async {
      final source = sourceFile('''
        ${entity(withBody: r'''
          @TargetIdProperty('customerRef')
          final customer = ToOne<Customer>();
        ''')}
        
        ${entity(withName: 'Customer', withBody: r'''
          @Backlink('customer')
          final backRel = ToMany<Example>();
        ''')}
      ''');

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      final customerEntity = testEnv.model.findEntityByName('Customer')!;
      var backlinkSource = customerEntity.backlinks.first.source;
      expect(backlinkSource, isA<BacklinkSourceProperty>());
      expect(
        (backlinkSource as BacklinkSourceProperty).srcProp.relationField,
        'customer',
      );
    });

    test('ToOne target ID property name conflict', () async {
      // Note: unlike in Java, for Dart it's also not supported to "expose" the
      // target ID (relation) property.
      final source = sourceFile(
        entity(
          withBody: r'''
          int? customerId; // conflicts
          final customer = ToOne<Example>();
          ''',
        ),
      );

      await expectGeneratorThrows(
        source,
        'Property name conflicts with the target ID property "customerId"',
      );
    });

    test('HNSW annotation on unsupported type errors', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @HnswIndex(dimensions: 3)
          List<double>? coordinates;
          ''',
        ),
      );

      await expectGeneratorThrows(
        source,
        '@HnswIndex is only supported for float vector properties.',
      );
    });

    test('HNSW annotation default', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @Property(type: PropertyType.floatVector)
          @HnswIndex(dimensions: 3)
          List<double>? coordinates;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      // Assert final model created by generator
      final vectorProperty =
          testEnv.model.entities[0].findPropertyByName("coordinates")!;
      expect(vectorProperty.flags & OBXPropertyFlags.INDEXED != 0, true);
      expect(vectorProperty.indexId, isNotNull);
      expect(vectorProperty.hnswParams, isNotNull);
      expect(vectorProperty.hnswParams!.dimensions, 3);
      expect(vectorProperty.hnswParams!.neighborsPerNode, isNull);
      expect(vectorProperty.hnswParams!.indexingSearchCount, isNull);
      expect(vectorProperty.hnswParams!.flags, isNull);
      expect(vectorProperty.hnswParams!.distanceType, isNull);
      expect(vectorProperty.hnswParams!.reparationBacklinkProbability, isNull);
      expect(vectorProperty.hnswParams!.vectorCacheHintSizeKB, isNull);
      expect(vectorProperty.hnswParams!.quantization, isNull);
      expect(vectorProperty.hnswParams!.quantizationOversample, isNull);
      expect(vectorProperty.hnswParams!.quantizationRescoreFactor, isNull);
      expect(vectorProperty.hnswParams!.searchLevel, isNull);
      expect(vectorProperty.hnswParams!.buildLevel, isNull);
      expect(vectorProperty.hnswParams!.bruteForceMaxCandidates, isNull);
      expect(vectorProperty.hnswParams!.filteredSearchMaxNodes, isNull);
      expect(vectorProperty.hnswParams!.randomSeed, isNull);
    });

    test('HNSW annotation with all properties', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @Property(type: PropertyType.floatVector)
          @HnswIndex(
              dimensions: 3,
              neighborsPerNode: 30,
              indexingSearchCount: 100,
              flags: HnswFlags(
                  debugLogs: true,
                  debugLogsDetailed: true,
                  vectorCacheSimdPaddingOff: true),
              distanceType: VectorDistanceType.euclidean,
              reparationBacklinkProbability: 0.95,
              vectorCacheHintSizeKB: 2097152,
              quantization: VectorQuantization.turboQuant1_5,
              quantizationOversample: 2,
              quantizationRescoreFactor: 1.5,
              searchLevel: VectorSearchLevel.l10QualityMax,
              buildLevel: VectorBuildLevel.l1Fastest,
              bruteForceMaxCandidates: 100,
              filteredSearchMaxNodes: 1000,
              randomSeed: 0x123456789ABCDEF0)
          List<double>? coordinates;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      // Assert final model created by generator
      final vectorProperty =
          testEnv.model.entities[0].findPropertyByName("coordinates")!;
      expect(vectorProperty.flags & OBXPropertyFlags.INDEXED != 0, true);
      expect(vectorProperty.indexId, isNotNull);
      expect(vectorProperty.hnswParams, isNotNull);
      expect(vectorProperty.hnswParams!.dimensions, 3);
      expect(vectorProperty.hnswParams!.neighborsPerNode, 30);
      expect(vectorProperty.hnswParams!.indexingSearchCount, 100);
      final flags = vectorProperty.hnswParams!.flags;
      expect(flags, isNotNull);
      expect(flags! & OBXHnswFlags.DebugLogs != 0, true);
      expect(flags & OBXHnswFlags.DebugLogsDetailed != 0, true);
      expect(flags & OBXHnswFlags.VectorCacheSimdPaddingOff != 0, true);
      expect(
        vectorProperty.hnswParams!.distanceType,
        OBXVectorDistanceType.Euclidean,
      );
      expect(vectorProperty.hnswParams!.reparationBacklinkProbability, 0.95);
      expect(vectorProperty.hnswParams!.vectorCacheHintSizeKB, 2097152);
      expect(
        vectorProperty.hnswParams!.quantization,
        OBXHnswQuantType.TurboQuant1_5,
      );
      // An int literal for a double parameter is read as a double
      expect(vectorProperty.hnswParams!.quantizationOversample, 2.0);
      expect(vectorProperty.hnswParams!.quantizationRescoreFactor, 1.5);
      expect(
        vectorProperty.hnswParams!.searchLevel,
        OBXHnswSearchLevel.L10_QualityMax,
      );
      expect(
        vectorProperty.hnswParams!.buildLevel,
        OBXHnswBuildLevel.L1_Fastest,
      );
      expect(vectorProperty.hnswParams!.bruteForceMaxCandidates, 100);
      expect(vectorProperty.hnswParams!.filteredSearchMaxNodes, 1000);
      expect(vectorProperty.hnswParams!.randomSeed, 0x123456789ABCDEF0);
    });

    test('HNSW annotation with late init', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @Property(type: PropertyType.floatVector)
          @HnswIndex(flags: HnswFlags(lateInit: true))
          List<double>? coordinates;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      final vectorProperty =
          testEnv.model.entities[0].findPropertyByName("coordinates")!;
      expect(vectorProperty.hnswParams!.dimensions, isNull);
      expect(vectorProperty.hnswParams!.flags, OBXHnswFlags.LateInit);
    });

    test('HNSW annotation without dimensions', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @Property(type: PropertyType.floatVector)
          @HnswIndex()
          List<double>? coordinates;
          ''',
        ),
      );

      await expectGeneratorThrows(
        source,
        'unless the index uses late init (HnswFlags.lateInit)',
      );
    });

    test('HNSW annotation with illegal value', () async {
      final source = sourceFile(
        entity(
          withBody: r'''
          @Property(type: PropertyType.floatVector)
          @HnswIndex(dimensions: 3, quantizationOversample: 0.5)
          List<double>? coordinates;
          ''',
        ),
      );

      await expectGeneratorThrows(source, 'quantizationOversample');
    });

    test('Sync annotation with shared global IDs', () async {
      final source = sourceFile(r'''
      @Entity()
      @Sync(sharedGlobalIds: true)
      class Example {
        @Id(assignable: true)
        int id = 0;
      }
      ''');

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      // Assert final model created by generator
      var entity = testEnv.model.entities[0];
      expect(entity.flags & OBXEntityFlags.SYNC_ENABLED != 0, true);
      expect(entity.flags & OBXEntityFlags.SHARED_GLOBAL_IDS != 0, true);
      // Only a single property
      final idProperty = testEnv.model.entities[0].properties[0];
      expect(idProperty.flags & OBXPropertyFlags.ID_SELF_ASSIGNABLE != 0, true);
    });
  });

  group('SyncClock and SyncPrecedence annotations', () {
    test(
      '@SyncClock sets SYNC_CLOCK and @SyncPrecedence sets SYNC_PRECEDENCE property flags',
      () async {
        final source = sourceFile(
          entity(
            sync: true,
            withBody: r'''
              @SyncClock()
              int? clock;

              @SyncPrecedence()
              int? precedence;
              ''',
          ),
        );

        final testEnv = GeneratorTestEnv();
        await testEnv.run(source);

        final exampleEntity = testEnv.model.entities[0];
        expect(
          exampleEntity
              .findPropertyByName('clock')!
              .hasFlag(OBXPropertyFlags.SYNC_CLOCK),
          isTrue,
        );
        expect(
          exampleEntity
              .findPropertyByName('precedence')!
              .hasFlag(OBXPropertyFlags.SYNC_PRECEDENCE),
          isTrue,
        );
      },
    );

    Future<void> testAnnotationOnEntityWithoutSync(String annotation) async {
      final source = sourceFile(
        entity(
          withBody: '''
              $annotation()
              int? field;
              ''',
        ),
      );
      await expectGeneratorThrows(
        source,
        '$annotation can only be used on a property of a synced entity (annotated with @Sync)',
      );
    }

    test('@SyncClock on entity without @Sync errors', () async {
      await testAnnotationOnEntityWithoutSync('@SyncClock');
    });

    test('@SyncPrecedence on entity without @Sync errors', () async {
      await testAnnotationOnEntityWithoutSync('@SyncPrecedence');
    });

    Future<void> testDuplicateAnnotationOnEntity(String annotation) async {
      final source = sourceFile(
        entity(
          sync: true,
          withBody: '''
              $annotation()
              int? field1;

              $annotation()
              int? field2;
              ''',
        ),
      );
      await expectGeneratorThrows(
        source,
        'only one property can be annotated with $annotation, but found multiple',
      );
    }

    test('Two @SyncClock annotations on the same entity errors', () async {
      await testDuplicateAnnotationOnEntity('@SyncClock');
    });

    test('Two @SyncPrecedence annotations on the same entity errors', () async {
      await testDuplicateAnnotationOnEntity('@SyncPrecedence');
    });

    test(
      'Both @SyncClock and @SyncPrecedence on the same property errors',
      () async {
        final source = sourceFile(
          entity(
            sync: true,
            withBody: r'''
              @SyncClock()
              @SyncPrecedence()
              int? clockAndPrecedence;
              ''',
          ),
        );

        await expectGeneratorThrows(
          source,
          '@SyncClock and @SyncPrecedence cannot be used on the same property',
        );
      },
    );

    Future<void> testAnnotationOnNonIntProperty(String annotation) async {
      final source = sourceFile(
        entity(
          sync: true,
          withBody: '''
            $annotation()
            String? field;
            ''',
        ),
      );
      await expectGeneratorThrows(
        source,
        '$annotation can only be used on int (OBXPropertyType.Long) properties',
      );
    }

    test('@SyncClock on a non-int property errors', () async {
      await testAnnotationOnNonIntProperty('@SyncClock');
    });

    test('@SyncPrecedence on a non-int property errors', () async {
      await testAnnotationOnNonIntProperty('@SyncPrecedence');
    });
  });

  group("ExternalType and ExternalName annotations", () {
    test('annotations work on @Entity', () async {
      final source = sourceFile(r'''
      @Entity()
      @ExternalName(name: 'my-mongo-entity')     
      class Example {
        @Id()
        int id = 0;
      }
      ''');

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      final entity = testEnv.model.entities[0];
      expect(entity.externalName, "my-mongo-entity");
    });

    test('all supported types for @Id properties', () async {
      final source = sourceFile(r'''
      @Entity()
      class MongoIdEntity {
        @Id()
        @ExternalType(type: ExternalPropertyType.mongoId)
        int id = 0;
      }

      @Entity()
      class UuidEntity {
        @Id()
        @ExternalType(type: ExternalPropertyType.uuid)
        int id = 0;
      }

      @Entity()
      class UuidStringEntity {
        @Id()
        @ExternalType(type: ExternalPropertyType.uuidString)
        int id = 0;
      }

      @Entity()
      class UuidV4Entity {
        @Id()
        @ExternalType(type: ExternalPropertyType.uuidV4)
        int id = 0;
      }

      @Entity()
      class UuidV4StringEntity {
        @Id()
        @ExternalType(type: ExternalPropertyType.uuidV4String)
        int id = 0;
      }
      ''');

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      int? getIdPropertyExternalType(String entityName) {
        return testEnv.model
            .findEntityByName(entityName)!
            .findPropertyByName('id')!
            .externalType;
      }

      expect(
        getIdPropertyExternalType('MongoIdEntity'),
        OBXExternalPropertyType.MongoId,
      );
      expect(
        getIdPropertyExternalType('UuidEntity'),
        OBXExternalPropertyType.Uuid,
      );
      expect(
        getIdPropertyExternalType('UuidStringEntity'),
        OBXExternalPropertyType.UuidString,
      );
      expect(
        getIdPropertyExternalType('UuidV4Entity'),
        OBXExternalPropertyType.UuidV4,
      );
      expect(
        getIdPropertyExternalType('UuidV4StringEntity'),
        OBXExternalPropertyType.UuidV4String,
      );
    });

    test('all supported types for byte vector properties', () async {
      // All possible mappings for ObjectBox Bytes (byte vector) according to
      // the developer docs.
      // https://sync.objectbox.io/mongodb-sync-connector/mongodb-data-mapping#special-types
      final source = sourceFile(
        entity(
          withBody: r'''
          @Property(type: PropertyType.byteVector)
          @ExternalType(type: ExternalPropertyType.decimal128)
          List<int>? decimal128;
          
          @Property(type: PropertyType.byteVector)
          @ExternalType(type: ExternalPropertyType.mongoId)
          List<int>? mongoId;
          
          @Property(type: PropertyType.byteVector)
          @ExternalType(type: ExternalPropertyType.mongoBinary)
          List<int>? mongoBinary;
                    
          @Property(type: PropertyType.byteVector)
          @ExternalType(type: ExternalPropertyType.uuid)
          @ExternalName(name: 'my-mongo-uuid')
          List<int>? mongoUuid;

          @Property(type: PropertyType.byteVector)
          @ExternalType(type: ExternalPropertyType.uuidV4)
          List<int>? uuidV4;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      var testEntity = testEnv.model.entities[0];

      expect(
        testEntity.findPropertyByName("decimal128")!.externalType,
        OBXExternalPropertyType.Decimal128,
      );

      expect(
        testEntity.findPropertyByName("mongoId")!.externalType,
        OBXExternalPropertyType.MongoId,
      );

      expect(
        testEntity.findPropertyByName("mongoBinary")!.externalType,
        OBXExternalPropertyType.MongoBinary,
      );

      final uuidProp = testEntity.findPropertyByName("mongoUuid")!;
      expect(uuidProp.externalType, OBXExternalPropertyType.Uuid);
      expect(uuidProp.externalName, "my-mongo-uuid");

      expect(
        testEntity.findPropertyByName("uuidV4")!.externalType,
        OBXExternalPropertyType.UuidV4,
      );
    });

    test('all supported types for string properties', () async {
      // All possible mappings for ObjectBox String and String Vector according
      // to the developer docs.
      // https://sync.objectbox.io/mongodb-sync-connector/mongodb-data-mapping#special-types
      final source = sourceFile(
        entity(
          withBody: r'''
          @ExternalType(type: ExternalPropertyType.decimal128)
          String? decimal128;

          @ExternalType(type: ExternalPropertyType.javaScript)
          String? javaScript;

          @ExternalType(type: ExternalPropertyType.jsonToNative)
          String? jsonToNative;

          @ExternalType(type: ExternalPropertyType.mongoId)
          String? mongoId;

          @ExternalType(type: ExternalPropertyType.uuid)
          String? uuid;

          @ExternalType(type: ExternalPropertyType.uuidV4)
          String? uuidV4;
          
          /// String vector
          @ExternalType(type: ExternalPropertyType.mongoRegex)
          List<String>? mongoRegex;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      var testEntity = testEnv.model.entities[0];

      expect(
        testEntity.findPropertyByName("decimal128")!.externalType,
        OBXExternalPropertyType.Decimal128,
      );

      expect(
        testEntity.findPropertyByName("javaScript")!.externalType,
        OBXExternalPropertyType.JavaScript,
      );

      expect(
        testEntity.findPropertyByName("jsonToNative")!.externalType,
        OBXExternalPropertyType.JsonToNative,
      );

      expect(
        testEntity.findPropertyByName("mongoId")!.externalType,
        OBXExternalPropertyType.MongoId,
      );

      expect(
        testEntity.findPropertyByName("uuid")!.externalType,
        OBXExternalPropertyType.Uuid,
      );

      expect(
        testEntity.findPropertyByName("uuidV4")!.externalType,
        OBXExternalPropertyType.UuidV4,
      );

      expect(
        testEntity.findPropertyByName("mongoRegex")!.externalType,
        OBXExternalPropertyType.MongoRegex,
      );
    });

    test('all supported types for flex and long properties', () async {
      // All possible mappings for ObjectBox Flex and Long (64-bit int)
      // according to the developer docs.
      // https://sync.objectbox.io/mongodb-sync-connector/mongodb-data-mapping#special-types
      final source = sourceFile(
        entity(
          withBody: r'''
          @ExternalType(type: ExternalPropertyType.flexMap)
          Map<String, Object?>? flexMap;

          @ExternalType(type: ExternalPropertyType.flexVector)
          List<Object?>? flexVector;

          @ExternalType(type: ExternalPropertyType.mongoTimestamp)
          int? mongoTimestamp;
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      var testEntity = testEnv.model.entities[0];

      expect(
        testEntity.findPropertyByName("flexMap")!.externalType,
        OBXExternalPropertyType.FlexMap,
      );

      expect(
        testEntity.findPropertyByName("flexVector")!.externalType,
        OBXExternalPropertyType.FlexVector,
      );

      expect(
        testEntity.findPropertyByName("mongoTimestamp")!.externalType,
        OBXExternalPropertyType.MongoTimestamp,
      );
    });

    test('annotations work on ToMany (standalone) relations', () async {
      final source = sourceFile(
        entity(
          withName: 'Student',
          withBody: r'''
          @ExternalType(type: ExternalPropertyType.mongoId)
          final rel1 = ToMany<Student>();
          
          @ExternalType(type: ExternalPropertyType.uuid)
          @ExternalName(name: 'my-courses-rel')
          final rel2 = ToMany<Student>();
          ''',
        ),
      );

      final testEnv = GeneratorTestEnv();
      await testEnv.run(source);

      final relation1 = testEnv.model.entities[0].findRelationByName("rel1")!;
      expect(relation1.externalType, OBXExternalPropertyType.MongoId);

      final relation2 = testEnv.model.entities[0].findRelationByName("rel2")!;
      expect(relation2.externalType, OBXExternalPropertyType.Uuid);
      expect(relation2.externalName, "my-courses-rel");
    });
  });

  group("Flex properties", () {
    /// Runs the generator for an entity with the given [body] and expects all
    /// properties (except the ID) to be Flex properties of the kind given in
    /// [expectedKinds] that use the matching query property class.
    Future<void> expectFlexProperties(
      String body,
      Map<String, FlexKind> expectedKinds,
    ) async {
      String queryPropertyClass(FlexKind kind) => switch (kind) {
        FlexKind.value => 'QueryFlexValueProperty',
        FlexKind.map => 'QueryFlexMapProperty',
        FlexKind.list || FlexKind.listOfMaps => 'QueryFlexVectorProperty',
      };

      final testEnv = GeneratorTestEnv();
      await testEnv.run(
        sourceFile(entity(withName: 'FlexEntity', withBody: body)),
        generatedCodeMatcher: decodedMatches(
          allOf([
            for (final MapEntry(key: name, value: kind)
                in expectedKinds.entries)
              matches(
                RegExp(
                  'static final $name =\\s*'
                  'obx\\.${queryPropertyClass(kind)}<FlexEntity>\\(',
                ),
              ),
          ]),
        ),
      );

      final testEntity = testEnv.model.entities[0];
      expect(testEntity.properties.length, expectedKinds.length + 1);
      expect(testEntity.findPropertyByName('id')!.flexKind, isNull);
      expectedKinds.forEach((name, kind) {
        final property = testEntity.findPropertyByName(name)!;
        expect(
          property.type,
          OBXPropertyType.Flex,
          reason: 'Property "$name" should be of Flex type',
        );
        expect(property.flexKind, kind, reason: 'Flex kind of "$name"');
      });
    }

    test('Flex Map type detection', () async {
      await expectFlexProperties(
        r'''
          // Auto-detected Map<String, dynamic> - nullable
          Map<String, dynamic>? flexDynamic;
        
          // Auto-detected Map<String, Object?> - nullable
          Map<String, Object?>? flexObject;
          
          // Auto-detected Map<String, Object> (non-nullable values) - nullable
          Map<String, Object>? flexObjectNonNull;
        
          // Non-nullable with default empty map
          Map<String, dynamic> flexNonNull = {};
        
          // Explicit annotation
          @Property(type: PropertyType.flex)
          Map<String, dynamic>? flexExplicit;
          ''',
        {
          'flexDynamic': FlexKind.map,
          'flexObject': FlexKind.map,
          'flexObjectNonNull': FlexKind.map,
          'flexNonNull': FlexKind.map,
          'flexExplicit': FlexKind.map,
        },
      );
    });

    test('Flex List type detection', () async {
      await expectFlexProperties(
        r'''
          // Auto-detected List<dynamic> - nullable
          List<dynamic>? flexDynamic;
        
          // Auto-detected List<Object?> - nullable
          List<Object?>? flexObject;
        
          // Auto-detected List<Object> (non-nullable elements) - nullable
          List<Object>? flexObjectNonNull;
        
          // Non-nullable with default empty list
          List<dynamic> flexNonNull = [];
        
          // Auto-detected List<Map<String, dynamic>> - nullable
          List<Map<String, dynamic>>? flexListOfMaps;
        
          // Auto-detected List<Map<String, Object?>> - nullable
          List<Map<String, Object?>>? flexListOfMapsObject;
          
          // Not detected: list of maps with non-nullable map values
          List<Map<String, Object>>? unsupported;

          // Explicit annotation
          @Property(type: PropertyType.flex)
          List<dynamic>? flexExplicit;
          ''',
        {
          'flexDynamic': FlexKind.list,
          'flexObject': FlexKind.list,
          'flexObjectNonNull': FlexKind.list,
          'flexNonNull': FlexKind.list,
          'flexListOfMaps': FlexKind.listOfMaps,
          'flexListOfMapsObject': FlexKind.listOfMaps,
          'flexExplicit': FlexKind.list,
        },
      );
    });

    test('Flex Value type detection', () async {
      await expectFlexProperties(
        r'''
          // Auto-detected dynamic
          dynamic flexDynamic;
        
          // Auto-detected Object?
          Object? flexObject;
          
          // Explicit annotation still works
          @Property(type: PropertyType.flex)
          dynamic flexDynamicExplicit;
          
          @Property(type: PropertyType.flex)
          Object? flexObjectExplicit;
          ''',
        {
          'flexDynamic': FlexKind.value,
          'flexObject': FlexKind.value,
          'flexDynamicExplicit': FlexKind.value,
          'flexObjectExplicit': FlexKind.value,
        },
      );
    });

    final errorUnsupported =
        "'FlexEntity.unsupported': PropertyType.flex can only be used with";

    test('Flex unsupported non-null object errors', () async {
      final source = sourceFile(
        entity(
          withName: 'FlexEntity',
          withBody: r'''
          @Property(type: PropertyType.flex)
          Object unsupported;  
          ''',
        ),
      );

      await expectGeneratorThrows(source, errorUnsupported);
    });

    test('Flex unsupported list of maps with non-null values errors', () async {
      final source = sourceFile(
        entity(
          withName: 'FlexEntity',
          withBody: r'''
          @Property(type: PropertyType.flex)
          List<Map<String, Object>>? unsupported;
          ''',
        ),
      );

      await expectGeneratorThrows(source, errorUnsupported);
    });

    test('Flex type implementing Map errors', () async {
      final source = sourceFile('''
        ${entity(withName: 'FlexEntity', withBody: r'''
          @Property(type: PropertyType.flex)
          MyMap? unsupported;
        ''')}

        abstract class MyMap implements Map<String, Object?> {}
      ''');

      await expectGeneratorThrows(source, errorUnsupported);
    });
  });

  test('Generator-only attributes are not written to model JSON', () {
    // Set all attributes, so all keys are written. Note that not all of these
    // combinations are valid, this only tests serialization.
    final entity = ModelEntity.create(
      IdUid(1, 10),
      'Example',
      null,
      uidRequest: true,
    );
    entity.lastPropertyId = IdUid(2, 42);
    entity.externalName = 'example-ext';
    entity.flags = OBXEntityFlags.SYNC_ENABLED;
    entity.constructorParams = ['id positional int'];
    entity.properties.add(
      ModelProperty.create(
        IdUid(1, 41),
        'id',
        OBXPropertyType.Long,
        flags: OBXPropertyFlags.ID,
        dartFieldType: 'int',
        entity: entity,
      ),
    );
    entity.properties.add(
      ModelProperty.create(
          IdUid(2, 42),
          'prop',
          OBXPropertyType.Flex,
          flags: OBXPropertyFlags.INDEXED,
          indexId: '1:50',
          dartFieldType: 'Map<String, Object?>?',
          relationTarget: 'Target',
          uidRequest: true,
          dartType: PropertyType.flex,
          flexKind: FlexKind.map,
          entity: entity,
        )
        ..relationField = 'propRel'
        ..hnswParams = ModelHnswParams(dimensions: 3)
        ..externalName = 'prop-ext'
        ..externalType = OBXExternalPropertyType.FlexMap,
    );
    entity.relations.add(
      ModelRelation.create(
        IdUid(1, 20),
        'rel',
        targetId: '2:30',
        targetName: 'Target',
        externalName: 'rel-ext',
        externalType: OBXExternalPropertyType.UuidVector,
        uidRequest: true,
      ),
    );
    entity.backlinks.add(
      ModelBacklink(name: 'backlink', srcEntity: 'Source', srcField: 'field'),
    );

    final modelJsonEntityKeys = {
      ModelEntityKey.id,
      ModelEntityKey.lastPropertyId,
      ModelEntityKey.name,
      ModelEntityKey.externalName,
      ModelEntityKey.flags,
      ModelEntityKey.properties,
      ModelEntityKey.relations,
    };
    final generatorOnlyEntityKeys = {
      ModelEntityKey.backlinks,
      ModelEntityKey.constructorParams,
      ModelEntityKey.uidRequest,
    };
    final modelJsonPropertyKeys = {
      ModelPropertyKey.id,
      ModelPropertyKey.name,
      ModelPropertyKey.indexId,
      ModelPropertyKey.type,
      ModelPropertyKey.externalName,
      ModelPropertyKey.externalType,
      ModelPropertyKey.flags,
      ModelPropertyKey.relationTarget,
    };
    final generatorOnlyPropertyKeys = {
      ModelPropertyKey.relationField,
      ModelPropertyKey.dartFieldType,
      ModelPropertyKey.uidRequest,
      ModelPropertyKey.hnswParams,
      ModelPropertyKey.dartType,
      ModelPropertyKey.flexKind,
    };
    final modelJsonRelationKeys = {
      ModelRelationKey.id,
      ModelRelationKey.name,
      ModelRelationKey.externalName,
      ModelRelationKey.externalType,
      ModelRelationKey.targetId,
    };
    final generatorOnlyRelationKeys = {
      ModelRelationKey.targetName,
      ModelRelationKey.uidRequest,
    };

    Set<String> keysOf(Object? map) =>
        (map as Map<String, dynamic>).keys.toSet();
    Object? propertyMap(Map<String, dynamic> entityMap) =>
        (entityMap[ModelEntityKey.properties] as List)[1];
    Object? relationMap(Map<String, dynamic> entityMap) =>
        (entityMap[ModelEntityKey.relations] as List)[0];

    // All keys are written for the generator (EntityResolver to CodeBuilder)
    final map = entity.toMap();
    expect(keysOf(map), {...modelJsonEntityKeys, ...generatorOnlyEntityKeys});
    expect(keysOf(propertyMap(map)), {
      ...modelJsonPropertyKeys,
      ...generatorOnlyPropertyKeys,
    });
    expect(keysOf(relationMap(map)), {
      ...modelJsonRelationKeys,
      ...generatorOnlyRelationKeys,
    });
    // and all attributes are restored when reading
    expect(ModelEntity.fromMap(map, check: false).toMap(), map);

    // Generator-only keys are not written to the model JSON
    final modelJsonMap = entity.toMap(forModelJson: true);
    expect(keysOf(modelJsonMap), modelJsonEntityKeys);
    expect(keysOf(propertyMap(modelJsonMap)), modelJsonPropertyKeys);
    expect(keysOf(relationMap(modelJsonMap)), modelJsonRelationKeys);
  });

  group('GeneratorVersion', () {
    test('generated code includes GeneratorVersion parameter', () async {
      final source = sourceFile(entity());

      final testEnv = GeneratorTestEnv();
      // Verify the generated code contains the GeneratorVersion parameter.
      final expectedVersion =
          'generatorVersion: obx_int.GeneratorVersion.${generatorVersionLatest.name}';
      await testEnv.run(
        source,
        generatedCodeMatcher: decodedMatches(
          predicate<String>(
            (content) => content.contains(expectedVersion),
            'contains "$expectedVersion"',
          ),
        ),
      );
    });
  });

  test('generated bindings map has explicit type arguments', () {
    final code = CodeChunks.objectboxDart(ModelInfo.empty(), [], null);
    expect(
      code,
      contains('final bindings = <Type, obx_int.EntityDefinition<dynamic>>{'),
    );
  });

  group('ObjectBox Flutter dependency', () {
    String generate(List<String> dependencies) {
      final pubspec = Pubspec(
        'example',
        dependencies: {for (final dep in dependencies) dep: HostedDependency()},
      );
      return CodeChunks.objectboxDart(ModelInfo.empty(), [], pubspec) +
          CodeChunks.openStore(ModelInfo.empty(), pubspec);
    }

    void expectFlutterImport(String code, String package) {
      expect(code, contains("import 'package:$package/$package.dart';"));
      expect(code, contains('Future<obx.Store> openStore('));
      expect(code, contains('(await defaultStoreDirectory()).path'));
    }

    test('none (Dart Native)', () {
      final code = generate(['objectbox']);
      expect(code, isNot(contains('_flutter_libs')));
      expect(code, isNot(contains('objectbox_mesh_sync')));
      expect(code, contains('obx.Store openStore('));
      expect(code, isNot(contains('await defaultStoreDirectory()')));
    });

    test('objectbox_flutter_libs', () {
      expectFlutterImport(
        generate(['objectbox', 'objectbox_flutter_libs']),
        'objectbox_flutter_libs',
      );
    });

    test('objectbox_sync_flutter_libs', () {
      expectFlutterImport(
        generate(['objectbox', 'objectbox_sync_flutter_libs']),
        'objectbox_sync_flutter_libs',
      );
    });

    test('only objectbox_mesh_sync', () {
      expectFlutterImport(
        generate(['objectbox', 'objectbox_mesh_sync']),
        'objectbox_mesh_sync',
      );
    });

    test('objectbox_mesh_sync and objectbox_sync_flutter_libs', () {
      final code = generate([
        'objectbox',
        'objectbox_mesh_sync',
        'objectbox_sync_flutter_libs',
      ]);
      expectFlutterImport(code, 'objectbox_sync_flutter_libs');
      expect(code, isNot(contains('objectbox_mesh_sync')));
    });
  });
}
