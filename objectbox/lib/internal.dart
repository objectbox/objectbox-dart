/// This library serves as an entrypoint for generated code and objectbox tools.
/// Don't import into your own code, use 'objectbox.dart' instead.
library;

// The FlatBuffers types generated code uses. Note: the list readers with the
// same name as in flatbuffers_readers.dart (e.g. Uint16ListReader) are exported
// from there instead.
export 'src/flatbuffers/flat_buffers.dart'
    show
        BufferContext,
        Builder,
        ListReader,
        BoolReader,
        Int8Reader,
        Int16Reader,
        Uint16Reader,
        Int32Reader,
        Int64Reader,
        Float32Reader,
        Float64Reader,
        StringReader,
        Int8ListReader,
        Uint8ListReader;
export 'src/modelinfo/index.dart';
export 'src/native/bindings/flatbuffers_readers.dart';
export 'src/native/bindings/flexbuffers.dart';
export 'src/native/bindings/objectbox_c.dart'
    show
        OBXVectorDistanceType,
        OBXHnswFlags,
        OBXHnswQuantType,
        OBXHnswSearchLevel,
        OBXHnswBuildLevel;
export 'src/native/store.dart' show InternalStoreAccess;
export 'src/native/sync_mesh.dart' show MeshConfigInternal;
export 'src/relations/info.dart';
export 'src/relations/to_many.dart'
    show InternalToManyAccess, InternalToManyTestAccess;
