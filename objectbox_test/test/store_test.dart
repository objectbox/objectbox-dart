import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:async/async.dart';
import 'package:objectbox/src/store.dart';
import 'package:test/test.dart';

import 'entity.dart';
import 'entity_sync.dart';
import 'objectbox.g.dart';
import 'test_env.dart';

void main() {
  test('store reference', () {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    final store1 = env.store;
    // ignore: deprecated_member_use
    final store2 = Store.fromReference(getObjectBoxModel(), store1.reference);
    expect(store1, isNot(store2));
    expect(
      InternalStoreAccess.cStore(store1),
      InternalStoreAccess.cStore(store2),
    );

    final id = store1.box<TestEntity>().put(TestEntity(tString: 'foo'));
    expect(id, 1);
    final read = store2.box<TestEntity>().get(id);
    expect(read, isNotNull);
    expect(read!.tString, 'foo');
    store2.close();
  });

  test('in-memory store does not create files', () {
    final store = Store(
      getObjectBoxModel(),
      directory: "${Store.inMemoryPrefix}in-memory-test",
    );
    addTearDown(() => store.close());
    expect(Directory("in-memory-test").existsSync(), false);
    expect(Directory("memory").existsSync(), false);
    expect(Directory("memory:in-memory-test").existsSync(), false);
  });

  test('store attach fails if same isolate', () {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    expect(
      () => Store.attach(getObjectBoxModel(), env.dbDirPath),
      throwsA(
        predicate(
          (UnsupportedError e) =>
              e.message!.contains('Cannot create multiple Store instances'),
        ),
      ),
    );
  });

  test('store attach registers directory and provides reference', () async {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    final receivePort = ReceivePort();
    await Isolate.spawn(
      attachTwiceIsolate,
      StoreAttachIsolateInit(receivePort.sendPort, env.dbDirPath),
    );
    final results = await receivePort.first as List;
    receivePort.close();
    // Store.attach provides a usable reference
    // (previously threw LateInitializationError).
    expect(results[0], isTrue);
    // Attaching twice in the same isolate is rejected as documented
    // (previously succeeded, the attached store was never registered).
    expect(results[1], isTrue);
  });

  test('store attach remains open if main store closed', () async {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    final store1 = env.store;
    final receivePort = ReceivePort();
    final received = StreamQueue<dynamic>(receivePort);
    await Isolate.spawn(
      storeAttachIsolate,
      StoreAttachIsolateInit(receivePort.sendPort, env.dbDirPath),
    );
    final commandPort = await received.next as SendPort;

    // Check native instance pointer is different.
    final store2Address = await received.next as int;
    expect(InternalStoreAccess.cStore(store1).address, isNot(store2Address));

    final id = store1.box<TestEntity>().put(TestEntity(tString: 'foo'));
    expect(id, 1);
    // Close original store to test store remains open until all refs closed.
    store1.close();
    expect(Store.isOpen(env.dbDirPath), true);

    // Read data with attached store.
    commandPort.send(id);
    final readtString = await received.next as String?;
    expect(readtString, isNotNull);
    expect(readtString, 'foo');

    // Close attached store, should close store completely.
    commandPort.send(null);
    await received.next;
    expect(Store.isOpen(env.dbDirPath), false);

    // Dispose StreamQueue.
    await received.cancel();
  });

  // This verifies the example given in the Store.attach docs to close a store
  // used by a worker isolate when the parent isolate shuts down works.
  test(
    'worker store can be closed using parent isolate exit callback',
    () async {
      final env = TestEnv('store');
      addTearDown(() => env.closeAndDelete());

      final parentResponsePort = ReceivePort();
      final workerResponsePort = ReceivePort();
      final parentResponses = StreamQueue<dynamic>(parentResponsePort);
      final workerResponses = StreamQueue<dynamic>(workerResponsePort);
      addTearDown(() async {
        await parentResponses.cancel();
        await workerResponses.cancel();
      });

      await Isolate.spawn(exitTestMainIsolate, [
        env.dbDirPath,
        workerResponsePort.sendPort,
        parentResponsePort.sendPort,
      ]);
      final parentCommandPort = await parentResponses.next as SendPort;

      // Worker isolate confirms it attached and set up its exit listener.
      expect(await workerResponses.next, 'attached');

      // Close the store here so it's only kept open by the worker.
      env.store.close();
      // While the parent isolate is still alive the store must remain open.
      expect(Store.isOpen(env.dbDirPath), true);

      // Once the parent isolate exits, the worker's exit listener triggers,
      // closing its attached store and reporting back before it exits itself.
      parentCommandPort.send(null);
      expect(await workerResponses.next, 'closed');
      expect(Store.isOpen(env.dbDirPath), false);
    },
  );

  test('store attach with configuration', () {
    final name = "store";
    final env = TestEnv(name);
    // Closing manually below, but clean up if any expect fails before
    addTearDown(() => env.closeAndDelete());

    // Get store config.
    final storeConfig = env.store.configuration();
    expect(storeConfig.id, isNot(0));

    // Obtain store by ID.
    var store = StoreInternal.attachByConfiguration(storeConfig);
    expect(store.configuration().id, storeConfig.id);
    // Release reference.
    store.close();

    // Try again to obtain by ID.
    final store2 = StoreInternal.attachByConfiguration(storeConfig);
    expect(store2.configuration().id, storeConfig.id);
    store2.close();

    // Close underlying store, should not longer be able to obtain by ID.
    env.closeAndDelete();
    expect(
      () => StoreInternal.attachByConfiguration(storeConfig),
      throwsA(
        predicate(
          (ObjectBoxException e) => e.message == "failed to create store",
        ),
      ),
    );

    // Re-open underlying store, store ID should have changed.
    final env2 = TestEnv(name);
    addTearDown(() => env2.closeAndDelete());
    expect(env2.store.configuration().id, isNot(storeConfig.id));
  });

  test('store is open', () {
    final name = 'store';
    expect(Store.isOpen(''), false);
    expect(Store.isOpen(TestEnv.testDbDirPath(name)), false);
    expect(Store.isOpen(TestEnv.testDbDirPath(name, inMemory: true)), false);

    final env = TestEnv(name);
    // Closing manually below, but clean up if any expect fails before
    addTearDown(() => env.closeAndDelete());

    expect(env.store.isClosed(), false);
    expect(Store.isOpen(env.dbDirPath), true);

    env.closeAndDelete();

    expect(env.store.isClosed(), true);
    expect(Store.isOpen(env.dbDirPath), false);
  });

  // Note: Additional transaction tests are in box_test.dart!

  test('transactions', () {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    expect(TxMode.values.length, 2);
    for (var mode in TxMode.values) {
      // Returned value falls through.
      expect(env.store.runInTransaction(mode, () => 1), 1);

      // Async callbacks are forbidden.
      final asyncCallbacks = [
        () async => null,
        () => Future<int>.delayed(const Duration(milliseconds: 1)),
        Future<void>.value,
      ];
      for (var callback in asyncCallbacks) {
        expect(
          () => env.store.runInTransaction(mode, callback),
          throwsA(
            predicate(
              (UnsupportedError e) => e.toString().contains(
                '"async" function in a transaction is not allowed',
              ),
            ),
          ),
        );
      }

      // Functions that [Never] finish won't be executed at all.
      expect(
        () => env.store.runInTransaction(mode, () => throw 'hey there'),
        throwsA(
          predicate(
            (UnsupportedError e) => e.toString().contains(
              'Given transaction callback always fails.',
            ),
          ),
        ),
      );
    }
  });

  test('nested transactions create their own transaction', () {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());
    final store = env.store;

    // Unlike the Java API, nested transactions are created.
    InternalStoreAccess.runInTransaction(store, TxMode.write, (outer) {
      InternalStoreAccess.runInTransaction(store, TxMode.read, (inner) {
        expect(inner, isNot(same(outer)));
      });
      InternalStoreAccess.runInTransaction(store, TxMode.write, (inner) {
        expect(inner, isNot(same(outer)));
      });
    });
  });

  test('async transactions', () async {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    expect(TxMode.values.length, 2);
    for (var mode in TxMode.values) {
      // Returned value falls through.
      expect(
        await env.store.runInTransactionAsync(mode, (store, param) => 1, null),
        1,
      );

      // Async callbacks are forbidden.
      final asyncCallbacks = [
        (Store s, Object? p) async => null,
        (Store s, Object? p) =>
            Future<int>.delayed(const Duration(milliseconds: 1)),
        (Store s, Object? p) => Future<void>.value(),
      ];
      for (var callback in asyncCallbacks) {
        try {
          await env.store.runInTransactionAsync(mode, callback, null);
          fail("Should throw UnsupportedError");
        } on UnsupportedError catch (e) {
          expect(
            e.message,
            'Executing an "async" function in a transaction is not allowed.',
          );
        }
      }

      // Functions that [Never] finish won't be executed at all.
      try {
        await env.store.runInTransactionAsync(mode, (store, param) {
          throw 'Should never execute';
        }, null);
      } on UnsupportedError catch (e) {
        expect(e.message, 'Given transaction callback always fails.');
      }
    }
  });

  test('store multi-open', () {
    final stores = <Store>[];

    createStore(String? dir) {
      stores.add(Store(getObjectBoxModel(), directory: dir));
    }

    createMustFail(String? dir) {
      expect(
        () => createStore(dir),
        throwsA(
          predicate(
            (UnsupportedError e) => e.toString().contains('same directory'),
          ),
        ),
      );
    }

    createStore(null); // uses directory 'objectbox'
    createMustFail(null);
    createMustFail('objectbox');

    Directory.current = 'objectbox';
    createMustFail('.');
    createMustFail('../objectbox');

    // restore the directory so other tests won't fail
    Directory.current = '../';

    for (var store in stores) {
      store.close();
    }
    createStore(null);

    for (var store in stores) {
      store.close();
    }
    Directory('objectbox').deleteSync(recursive: true);
  });

  test('store create close multiple', () {
    final dir = Directory('testdata-store');
    if (dir.existsSync()) dir.deleteSync(recursive: true);

    for (var i = 0; i < 1000; i++) {
      final store = Store(getObjectBoxModel(), directory: dir.path);
      store.close();
    }

    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('store create close multiple async', () async {
    final dir = Directory('testdata-store');
    if (dir.existsSync()) dir.deleteSync(recursive: true);

    for (var i = 0; i < 100; i++) {
      final createStoreFuture = Future.delayed(
        const Duration(milliseconds: 1),
        () => Store(getObjectBoxModel(), directory: dir.path),
      );
      final store = await createStoreFuture;
      store.close();
    }

    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('openStore()', () {
    final store = openStore(directory: 'objectbox');
    store.close();
    Directory('objectbox').deleteSync(recursive: true);
  });

  test('store options', () {
    final store = Store(
      getObjectBoxModel(),
      directory: 'store',
      maxDBSizeInKB: 100,
      fileMode: int.parse('0666', radix: 8),
      maxReaders: 5,
      debugFlags:
          DebugFlags.logTransactionsRead | DebugFlags.logTransactionsWrite,
      queriesCaseSensitiveDefault: false,
      macosApplicationGroup: 'foo-bar',
    );

    store.close();
    Directory('store').deleteSync(recursive: true);
  });

  test('store readOnly', () {
    final dir = Directory('read-only-store');
    if (dir.existsSync()) dir.deleteSync(recursive: true);

    // Create a database and add data (not possible in read-only mode as it
    // requires the initial schema update).
    var store = Store(getObjectBoxModel(), directory: dir.path);
    expect(store.box<TestEntity>().put(TestEntity(tString: 'read-only')), 1);
    store.close();

    store = Store(getObjectBoxModel(), directory: dir.path, readOnly: true);
    try {
      expect(store.openedWithPreviousCommit, isFalse);
      final box = store.box<TestEntity>();
      expect(box.get(1)!.tString, 'read-only');
      expect(
        () => box.put(TestEntity()),
        throwsA(
          isStateError.having(
            (e) => e.message,
            'message',
            contains('read only'),
          ),
        ),
      );
      expect(
        () => store.removeAll(),
        throwsA(
          isStateError.having(
            (e) => e.message,
            'message',
            contains('read only'),
          ),
        ),
      );
    } finally {
      store.close();
      dir.deleteSync(recursive: true);
    }
  });

  test('store usePreviousCommit', () {
    final dir = Directory('previous-commit-store');
    if (dir.existsSync()) dir.deleteSync(recursive: true);

    var store = Store(getObjectBoxModel(), directory: dir.path);
    final box = store.box<TestEntity>();
    box.put(TestEntity(tString: 'first commit'));
    box.put(TestEntity(tString: 'second commit'));
    store.close();

    store = Store(
      getObjectBoxModel(),
      directory: dir.path,
      usePreviousCommit: true,
      readOnly: true,
    );
    try {
      expect(store.openedWithPreviousCommit, isTrue);
      // The second put is ignored as it is the latest commit.
      final objects = store.box<TestEntity>().getAll();
      expect(objects.length, 1);
      expect(objects[0].tString, 'first commit');
    } finally {
      store.close();
      dir.deleteSync(recursive: true);
    }
  });

  test('store validateOnOpen', () {
    final dir = Directory('validate-store');
    if (dir.existsSync()) dir.deleteSync(recursive: true);

    var store = Store(getObjectBoxModel(), directory: dir.path);
    store.box<TestEntity>().put(TestEntity(tString: 'validate'));
    store.close();

    // A healthy database passes validation and works as usual.
    store = Store(
      getObjectBoxModel(),
      directory: dir.path,
      validateOnOpenPageLimit: 20,
      validateOnOpenPagesFlags: ValidateOnOpenPagesFlags.visitLeafPages,
      validateOnOpenKv: true,
    );
    try {
      expect(store.box<TestEntity>().get(1)!.tString, 'validate');
    } finally {
      store.close();
      dir.deleteSync(recursive: true);
    }
  });

  test('store macOS application group checks', () {
    // Note: the "store options" test tests a valid value
    expect(
      () => Store(
        getObjectBoxModel(),
        directory: 'store',
        macosApplicationGroup:
            'this-application-group-identifier-is-way-too-long',
      ),
      throwsA(
        isArgumentError.having(
          (e) => e.message,
          'message',
          contains('Must be at least 1 and at most 19 characters long'),
        ),
      ),
    );

    expect(
      () => Store(
        getObjectBoxModel(),
        directory: 'store',
        macosApplicationGroup: '',
      ),
      throwsA(
        isArgumentError.having(
          (e) => e.message,
          'message',
          contains('Must be at least 1 and at most 19 characters long'),
        ),
      ),
    );
  });

  test('store dbFileSize', () {
    final testEnv = TestEnv("db-file-size");
    addTearDown(() => testEnv.closeAndDelete());
    expect(Store.dbFileSize(testEnv.dbDirPath), isPositive);
  });

  test('store logLevel', () {
    final initialLevel = Store.logLevel;
    try {
      Store.logLevel = LogLevel.warn;
      expect(Store.logLevel, LogLevel.warn);
      Store.logLevel = LogLevel.error;
      expect(Store.logLevel, LogLevel.error);
    } finally {
      // Restore to not affect other tests.
      Store.logLevel = initialLevel;
    }
  });

  test('store dbSize and dbSizeOnDisk', () {
    final testEnv = TestEnv("db-size");
    addTearDown(() => testEnv.closeAndDelete());

    final store = testEnv.store;
    expect(store.dbSize, isPositive);
    if (testEnv.isInMemory) {
      expect(store.dbSizeOnDisk, isZero);
    } else {
      expect(store.dbSizeOnDisk, isPositive);
      expect(store.dbSize, store.dbSizeOnDisk);
    }

    // Put some data, size should grow.
    final sizeBefore = store.dbSize;
    testEnv.box.put(TestEntity.filled(id: 0));
    expect(store.dbSize, greaterThan(sizeBefore));
  });

  test('store prepareToClose', () {
    final testEnv = TestEnv("prepare-to-close");
    addTearDown(() => testEnv.closeAndDelete());

    final store = testEnv.store;
    store.box<TestEntity>().put(TestEntity(tString: 'closing'));
    store.prepareToClose();
    // Closing state: new transactions are rejected...
    expect(
      () => store.box<TestEntity>().put(TestEntity()),
      throwsA(
        isA<StorageException>().having(
          (e) => e.message,
          'message',
          contains('Store is closing'),
        ),
      ),
    );
    // ...and calling again or closing for real works fine.
    store.prepareToClose();
    testEnv.closeAndDelete();
  });

  test('store maxDBSizeInKB', () {
    final testDir = Directory('db-size-test');
    if (testDir.existsSync()) testDir.deleteSync(recursive: true);

    // The empty database file size differs a lot between platforms (notably on
    // macOS it is much larger). Also the database will already throw when
    // opening if max size is too low.
    // To work around this, but still test put for both the success and error
    // case, open with a large enough max size to...
    var store = Store(
      getObjectBoxModel(),
      directory: testDir.path,
      maxDBSizeInKB: 150,
    );
    addTearDown(() => store.close());
    var box = store.box<TestEntity>();
    // ...put at least one entity without error, ...
    box.put(TestEntity.filled(id: 0));
    // ...then put more until it fails with max size error.
    var sizeExceeded = false;
    for (var i = 0; i < 1000; i++) {
      try {
        box.put(TestEntity.filled(id: 0));
      } catch (e) {
        expect(e, isA<DbFullException>());
        sizeExceeded = true;
        break; // Don't put more
      }
    }
    expect(sizeExceeded, true);

    // Verify re-opening with larger max size allows to put more
    store.close();
    store = Store(
      getObjectBoxModel(),
      directory: testDir.path,
      maxDBSizeInKB: 14000,
    );
    store.box<TestEntity>().put(TestEntity.filled(id: 0));
  });

  test('store maxDataSizeInKB', () {
    final testDir = Directory('db-data-size-test');
    if (testDir.existsSync()) testDir.deleteSync(recursive: true);

    // Throws if setting both maxDBSizeInKB and maxDataSizeInKB
    // and data size is larger.
    expect(
      () => Store(
        getObjectBoxModel(),
        directory: testDir.path,
        maxDBSizeInKB: 42,
        maxDataSizeInKB: 43,
      ),
      throwsA(
        isArgumentError.having(
          (e) => e.message,
          'message',
          contains(
            'Maximum data size option must not exceed the maximum DB size',
          ),
        ),
      ),
    );

    // Verify max data size works:
    final store = Store(
      getObjectBoxModel(),
      directory: testDir.path,
      maxDataSizeInKB: 1,
    );
    addTearDown(() => store.close());
    final longString =
        "ObjectBox Flutter database is a great option for storing Dart objects locally in your cross-platform apps.";
    final box = store.box<TestEntity>();
    // If not exceeding data size, put succeeds, ...
    box.put(TestEntity.filled(id: 0, tString: longString));
    // ...if exceeding data size, put throws the special Dart exception.
    var sizeExceeded = false;
    for (var i = 0; i < 10; i++) {
      try {
        box.put(TestEntity.filled(id: 0, tString: longString));
      } catch (e) {
        expect(
          e,
          isA<DbMaxDataSizeExceededException>().having(
            (e) => e.message,
            "message",
            contains("Exceeded user-set maximum by [bytes]"),
          ),
        );
        sizeExceeded = true;
        break; // Don't put more
      }
    }
    expect(sizeExceeded, true);
  });

  test('store open in unicode symbol path', () async {
    final parentDir = Directory('unicode-test');
    await parentDir.create();
    final unicodeDir = Directory(
      '${parentDir.path}${Platform.pathSeparator}Îñţérñåţîöñåļîžåţîờñ',
    );
    final store = Store(getObjectBoxModel(), directory: unicodeDir.path);
    store.close();

    // Check only expected files and directories exist.
    final paths =
        await parentDir
            .list(recursive: true)
            .map((event) => event.path)
            .toList();
    expect(paths.length, 3);
    final expectedPaths = [
      unicodeDir.path,
      File('${unicodeDir.path}${Platform.pathSeparator}data.mdb').path,
      File('${unicodeDir.path}${Platform.pathSeparator}lock.mdb').path,
    ];
    expect(paths, containsAll(expectedPaths));

    parentDir.deleteSync(recursive: true);
  });

  test('store run in isolate', () async {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    final id = env.box.put(TestEntity(tString: 'foo'));
    final futureResult = env.store.runAsync(_readStringAndRemove, id);
    print('Count in main isolate: ${env.box.count()}');
    final String x = await futureResult;
    expect(x, 'foo!');
    expect(env.box.count(), 0); // Must be removed once awaited
  });

  test('store runAsync returns isolate error', () async {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    try {
      await env.store.runAsync(_producesIsolateError, 'nothing');
      fail("Should throw RemoteError");
    } on RemoteError {
      // expected
    }
  });

  test('store runAsync returns callback error', () async {
    final env = TestEnv('store');
    addTearDown(() => env.closeAndDelete());

    try {
      await env.store.runAsync(_producesCallbackError, 'nothing');
      fail("Should throw error produced by callback");
    } catch (e) {
      expect(e, isA<ArgumentError>());
      expect(e, predicate((ArgumentError e) => e.message == 'Return me'));
    }
  });

  group(
    'removeAll',
    () {
      late TestEnv env;
      late Store store;

      // The test model has sync-enabled types, to change those a started sync
      // client is required (but no server).
      SyncClient startSyncClient() =>
          SyncClient(store, ['ws://127.0.0.1:1'], [SyncCredentials.none()])
            ..start();

      List<int> counts() => [
        store.box<TestEntity>().count(),
        store.box<RelatedEntityA>().count(),
        store.box<TestEntityNonRel>().count(),
      ];

      /// Puts 1 [TestEntity] related to 3 [RelatedEntityA], and 2
      /// [TestEntityNonRel].
      void putObjects() {
        final source = TestEntity(tString: 'source');
        source.relA.target = RelatedEntityA(tInt: 1);
        source.relManyA.addAll([
          RelatedEntityA(tInt: 2),
          RelatedEntityA(tInt: 3),
        ]);
        store.box<TestEntity>().put(source);
        store.box<TestEntityNonRel>().putMany([
          TestEntityNonRel.filled(id: 0),
          TestEntityNonRel.filled(id: 0),
        ]);
        expect(counts(), [1, 3, 2]);
      }

      setUp(() {
        env = TestEnv('store-remove-all');
        store = env.store;
      });
      tearDown(() => env.closeAndDelete());

      test('removes objects of all types', () {
        startSyncClient();
        expect(store.removeAll(), 0);

        putObjects();
        store.box<TestEntitySynced>().put(TestEntitySynced(value: 1));

        expect(store.removeAll(), 7);
        expect(counts(), [0, 0, 0]);
        expect(store.box<TestEntitySynced>().count(), 0);
      });

      test('removes relations, does not re-use IDs', () {
        startSyncClient();
        putObjects();
        store.removeAll();

        final targetBox = store.box<RelatedEntityA>();
        expect(targetBox.put(RelatedEntityA()), 4);

        // Relations would show again if there are objects with the same IDs.
        targetBox.putMany([
          for (var id = 1; id <= 3; id++) RelatedEntityA(id: id),
        ]);
        store.box<TestEntity>().put(TestEntity(tString: 'same ID')..id = 1);
        expect(store.box<TestEntity>().get(1)!.relManyA, isEmpty);
        expect(targetBox.getAll().expand((a) => a.testEntities), isEmpty);
      });

      test('inside a write transaction', () {
        startSyncClient();
        putObjects();

        expect(
          () => store.runInTransaction(TxMode.write, () {
            expect(store.removeAll(), 6);
            expect(counts(), [0, 0, 0]);
            if (store.box<TestEntity>().isEmpty()) throw 'abort';
          }),
          throwsA('abort'),
        );
        expect(counts(), [1, 3, 2]);

        store.runInTransaction(TxMode.write, () {
          store.removeAll();
          store.box<TestEntityNonRel>().put(TestEntityNonRel.filled(id: 0));
        });
        expect(counts(), [0, 0, 1]);
      });

      test('removes nothing if it fails', () {
        startSyncClient();
        putObjects();

        // Fails after all other types, as it is last and not in the database.
        final model = store.configuration().modelDefinition.model;
        final unknown = model.createEntity('Unknown');
        // The generated code uses the same list for all model instances.
        addTearDown(() => model.entities.remove(unknown));
        expect(() => store.removeAll(), throwsArgumentError);
        expect(counts(), [1, 3, 2]);
      });

      test('notifies observers once', () async {
        startSyncClient();
        putObjects();

        final changes = <List<Type>>[];
        final queryCounts = <int>[];
        final subscriptions = [
          store.entityChanges.listen(changes.add),
          store.box<TestEntity>().query().watch().listen(
            (query) => queryCounts.add(query.count()),
          ),
        ];
        await yieldExecution();

        store.removeAll();
        final stopwatch = Stopwatch()..start();
        while ((changes.isEmpty || queryCounts.isEmpty) &&
            stopwatch.elapsed < const Duration(seconds: 10)) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        // Wait a little longer to detect additional events
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(changes, hasLength(1));
        expect(changes[0], containsAll([TestEntity, RelatedEntityA]));
        expect(queryCounts, [0]);

        for (var subscription in subscriptions) {
          await subscription.cancel();
        }
      });

      test('throws if writing is not possible', () {
        startSyncClient();
        expect(
          () => store.runInTransaction(TxMode.read, () => store.removeAll()),
          throwsStateError,
        );

        env.closeAndDelete();
        expect(
          () => store.removeAll(),
          throwsA(
            isStateError.having((e) => e.message, 'message', 'Store is closed'),
          ),
        );
      });

      test('fails without started sync client', () {
        putObjects();
        expect(
          () => store.removeAll(),
          throwsA(
            isStateError.having(
              (e) => e.message,
              'message',
              contains('sync has not been activated'),
            ),
          ),
        );
        expect(counts(), [1, 3, 2]);
      });

      test('queues removals for sync', () {
        final client = startSyncClient();
        store.box<TestEntitySynced>().put(TestEntitySynced(value: 1));
        store.box<TestEntityNonRel>().put(TestEntityNonRel.filled(id: 0));
        expect(client.outgoingMessageCount(), 1);

        expect(store.removeAll(), 2);
        expect(client.outgoingMessageCount(), 2);

        // Nothing to remove, so nothing to sync
        expect(store.removeAll(), 0);
        expect(client.outgoingMessageCount(), 2);
      });
    },
    skip:
        Sync.isAvailable()
            ? null
            : 'Sync is not available in the loaded database library',
  );
}

Future<String> _readStringAndRemove(Store store, int id) async {
  var box = store.box<TestEntity>();
  var testEntity = box.get(id);
  final result = '${testEntity!.tString!}!';
  print('Result in 2nd isolate: $result');
  final removed = box.remove(id);
  print('Removed in 2nd isolate: $removed');
  print('Count in 2nd isolate after remove: ${box.count()}');
  // Pointless Future to test async functions are supported.
  return await Future.delayed(const Duration(milliseconds: 10), () => result);
}

// Produce an error within the isolate that triggers the onError handler case.
// Errors because ReceivePort can not be sent via SendPort.
int _producesIsolateError(Store store, String param) {
  final port = ReceivePort();
  try {
    throw port;
  } finally {
    port.close();
  }
}

// Produce an error that is caught and sent, triggering the error thrown
// by callable case.
int _producesCallbackError(Store store, String param) {
  throw ArgumentError('Return me');
}

class StoreAttachIsolateInit {
  SendPort sendPort;
  String path;

  StoreAttachIsolateInit(this.sendPort, this.path);
}

void attachTwiceIsolate(StoreAttachIsolateInit init) {
  final store = Store.attach(getObjectBoxModel(), init.path);
  bool referenceWorks;
  try {
    // Store.attach is the replacement for Store.fromReference, so .reference
    // shouldn't be used. But test it works anyhow until the API is removed.
    // ignore: deprecated_member_use
    store.reference;
    referenceWorks = true;
  } catch (_) {
    referenceWorks = false;
  }
  bool doubleAttachThrew;
  try {
    Store.attach(getObjectBoxModel(), init.path).close();
    doubleAttachThrew = false;
  } on UnsupportedError {
    doubleAttachThrew = true;
  }
  store.close();
  init.sendPort.send([referenceWorks, doubleAttachThrew]);
}

void storeAttachIsolate(StoreAttachIsolateInit init) async {
  final store2 = Store.attach(getObjectBoxModel(), init.path);

  final commandPort = ReceivePort();
  init.sendPort.send(commandPort.sendPort);
  init.sendPort.send(InternalStoreAccess.cStore(store2).address);

  await for (final message in commandPort) {
    if (message is int) {
      final read = store2.box<TestEntity>().get(message);
      init.sendPort.send(read?.tString);
    } else if (message == null) {
      store2.close();
      init.sendPort.send(null);
      break;
    }
  }

  print('Store attach isolate finished');
  Isolate.exit();
}

/// The "parent" isolate from the doc example: spawns a worker isolate
/// passing along its own control port, then exits (returns) on command,
/// simulating a Flutter engine shutting down while the worker isolate
/// (and process) keeps running. So the test can clean up the store files, this
/// doesn't actually own the "original" store.
Future<void> exitTestMainIsolate(List<Object> args) async {
  final dbDirPath = args[0] as String;
  final testResponsePortWorker = args[1] as SendPort;
  final testResponsePortMain = args[2] as SendPort;

  await Isolate.spawn(exitTestWorkerIsolate, [
    dbDirPath,
    testResponsePortWorker,
    Isolate.current.controlPort,
  ]);

  final commands = ReceivePort();
  testResponsePortMain.send(commands.sendPort);
  // Wait until the test signals to exit.
  await commands.first;
  commands.close();
  // This isolate now exits, which should notify the worker's exit listener.
}

/// The "worker isolate" from the doc example: attaches to the store, and
/// closes it and itself once the spawning isolate exits.
void exitTestWorkerIsolate(List<Object> args) {
  final dbDirPath = args[0] as String;
  final testResponsePortWorker = args[1] as SendPort;
  final parentControlPort = args[2] as SendPort;

  final store = Store.attach(getObjectBoxModel(), dbDirPath);
  final parentExited = ReceivePort();
  Isolate(parentControlPort).addOnExitListener(parentExited.sendPort);
  parentExited.listen((_) {
    store.close();
    testResponsePortWorker.send('closed');
    Isolate.exit();
  });
  // Signal that this worker isolate is ready (attached and listening).
  testResponsePortWorker.send('attached');
  // This isolate keeps running due to the parentExited subscription.
}
