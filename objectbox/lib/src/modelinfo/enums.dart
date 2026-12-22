// Note: the enums in this file are copied from native/bindings/objectbox_c.dart
// to avoid package:ffi import which would break compatibility with web.

// ignore_for_file: public_member_api_docs, constant_identifier_names

import '../annotations.dart';

/// Maps [OBXPropertyType] to its string representation (name).
String obxPropertyTypeToString(int type) {
  switch (type) {
    case OBXPropertyType.Bool:
      return 'bool';
    case OBXPropertyType.Byte:
      return 'byte';
    case OBXPropertyType.Short:
      return 'short';
    case OBXPropertyType.Char:
      return 'char';
    case OBXPropertyType.Int:
      return 'int';
    case OBXPropertyType.Long:
      return 'long';
    case OBXPropertyType.Float:
      return 'float';
    case OBXPropertyType.Double:
      return 'double';
    case OBXPropertyType.String:
      return 'string';
    case OBXPropertyType.Date:
      return 'date';
    case OBXPropertyType.Relation:
      return 'relation';
    case OBXPropertyType.DateNano:
      return 'dateNano';
    case OBXPropertyType.ByteVector:
      return 'byteVector';
    case OBXPropertyType.CharVector:
      return 'charVector';
    case OBXPropertyType.ShortVector:
      return 'shortVector';
    case OBXPropertyType.IntVector:
      return 'intVector';
    case OBXPropertyType.LongVector:
      return 'longVector';
    case OBXPropertyType.FloatVector:
      return 'floatVector';
    case OBXPropertyType.DoubleVector:
      return 'doubleVector';
    case OBXPropertyType.StringVector:
      return 'stringVector';
    case OBXPropertyType.Flex:
      return 'flex';
  }

  throw ArgumentError.value(type, 'type', 'Invalid OBXPropertyType');
}

int propertyTypeToOBXPropertyType(PropertyType type) {
  switch (type) {
    case PropertyType.byte:
      return OBXPropertyType.Byte;
    case PropertyType.short:
      return OBXPropertyType.Short;
    case PropertyType.char:
      return OBXPropertyType.Char;
    case PropertyType.int:
      return OBXPropertyType.Int;
    case PropertyType.float:
      return OBXPropertyType.Float;
    case PropertyType.date:
    case PropertyType.dateUtc:
      return OBXPropertyType.Date;
    case PropertyType.dateNano:
    case PropertyType.dateNanoUtc:
      return OBXPropertyType.DateNano;
    case PropertyType.byteVector:
      return OBXPropertyType.ByteVector;
    case PropertyType.charVector:
      return OBXPropertyType.CharVector;
    case PropertyType.shortVector:
      return OBXPropertyType.ShortVector;
    case PropertyType.intVector:
      return OBXPropertyType.IntVector;
    case PropertyType.floatVector:
      return OBXPropertyType.FloatVector;
    case PropertyType.flex:
      return OBXPropertyType.Flex;
  }
}

/// Bit-flags defining the behavior of entities.
/// Note: Numbers indicate the bit position
sealed class OBXEntityFlags {
  /// Enable "data synchronization" for this entity type: objects will be synced with other stores over the network.
  /// It's possible to have local-only (non-synced) types and synced types in the same store (schema/data model).
  static const SYNC_ENABLED = 2;

  /// Makes object IDs for a synced types (SYNC_ENABLED is set) global.
  /// By default (not using this flag), the 64 bit object IDs have a local scope and are not unique globally.
  /// This flag tells ObjectBox to treat object IDs globally and thus no ID mapping (local <-> global) is performed.
  /// Often this is used with assignable IDs (ID_SELF_ASSIGNABLE property flag is set) and some special ID scheme.
  /// Note: typically you won't do this with automatically assigned IDs, set by the local ObjectBox store.
  /// Two devices would likely overwrite each other's object during sync as object IDs are prone to collide.
  /// It might be OK if you can somehow ensure that only a single device will create new IDs.
  static const SHARED_GLOBAL_IDS = 4;
}

/// Bit-flags defining the behavior of properties.
/// Note: Numbers indicate the bit position
sealed class OBXPropertyFlags {
  /// 64 bit long property (internally unsigned) representing the ID of the entity.
  /// May be combined with: NON_PRIMITIVE_TYPE, ID_MONOTONIC_SEQUENCE, ID_SELF_ASSIGNABLE.
  static const ID = 1;

  /// On languages like Java, a non-primitive type is used (aka wrapper types, allowing null)
  static const NON_PRIMITIVE_TYPE = 2;

  /// Unused yet
  static const NOT_NULL = 4;
  static const INDEXED = 8;

  /// Unused yet
  static const RESERVED = 16;

  /// Unique index
  static const UNIQUE = 32;

  /// Unused yet: Use a persisted sequence to enforce ID to rise monotonic (no ID reuse)
  static const ID_MONOTONIC_SEQUENCE = 64;

  /// Allow IDs to be assigned by the developer
  static const ID_SELF_ASSIGNABLE = 128;

  /// Unused yet
  static const INDEX_PARTIAL_SKIP_NULL = 256;

  /// Used by References for 1) back-references and 2) to clear references to deleted objects (required for ID reuse)
  static const INDEX_PARTIAL_SKIP_ZERO = 512;

  /// Virtual properties may not have a dedicated field in their entity class, e.g. target IDs of to-one relations
  static const VIRTUAL = 1024;

  /// Index uses a 32 bit hash instead of the value
  /// 32 bits is shorter on disk, runs well on 32 bit systems, and should be OK even with a few collisions
  static const INDEX_HASH = 2048;

  /// Index uses a 64 bit hash instead of the value
  /// recommended mostly for 64 bit machines with values longer >200 bytes; small values are faster with a 32 bit hash
  static const INDEX_HASH64 = 4096;

  /// The actual type of the variable is unsigned (used in combination with numeric OBXPropertyType_*).
  /// While our default are signed ints, queries & indexes need do know signing info.
  /// Note: Don't combine with ID (IDs are always unsigned internally).
  static const UNSIGNED = 8192;

  /// By defining an ID companion property, a special ID encoding scheme is activated involving this property.
  ///
  /// For Time Series IDs, a companion property of type Date or DateNano represents the exact timestamp.
  static const ID_COMPANION = 16384;

  /// Unique on-conflict strategy: the object being put replaces any existing conflicting object (deletes it).
  static const UNIQUE_ON_CONFLICT_REPLACE = 32768;

  /// If a date property has this flag (max. one per entity type), the date value specifies the time by which
  /// the object expires, at which point it MAY be removed (deleted), which can be triggered by an API call.
  static const EXPIRATION_TIME = 65536;

  /// Marks a Long (64-bit integer) property as the sync clock, a "hybrid logical clock" to resolve Sync conflicts.
  /// These clock values allow "last write wins" conflict resolution.
  /// There can be only one sync clock per sync entity type; which is also recommended for basic conflict resolution.
  /// For new objects, initialize a property value to 0 to reserve "a slot" in the object data.
  /// ObjectBox Sync will update this property automatically on put operations.
  /// As a hybrid clock, it combines a wall clock with a logical counter to compensate for some clock skew effects.
  static const SYNC_CLOCK = 131072;

  /// Marks a Long (64-bit integer) property as the "sync precedence" to customize Sync conflict resolution.
  /// Developer-assigned precedence values are then used to resolve conflicts via "higher precedence wins".
  /// Defining and assigning precedence values are completely in the hands of the developer (the ObjectBox user).
  /// There can be only one sync precedence per sync entity type.
  /// Typically, it is combined with a sync clock, with the latter being the tie-breaker for equal precedence values.
  static const SYNC_PRECEDENCE = 262144;
}

sealed class OBXPropertyType {
  /// < Not a actual type; represents an uninitialized or invalid type
  static const Unknown = 0;

  /// < A boolean (flag)
  static const Bool = 1;

  /// < 8-bit integer
  static const Byte = 2;

  /// < 16-bit integer
  static const Short = 3;

  /// < 16-bit character
  static const Char = 4;

  /// < 32-bit integer
  static const Int = 5;

  /// < 64-bit integer
  static const Long = 6;

  /// < 32-bit floating point number
  static const Float = 7;

  /// < 64-bit floating point number
  static const Double = 8;

  /// < UTF-8 encoded string (variable length)
  static const String = 9;

  /// < 64-bit (integer) timestamp; milliseconds since 1970-01-01 (unix epoch)
  static const Date = 10;

  /// < Relation to another entity
  static const Relation = 11;

  /// < High precision 64-bit timestamp; nanoseconds since 1970-01-01 (unix epoch)
  static const DateNano = 12;

  /// < Flexible" type, which may contain scalars (integers, floating points), strings or
  /// < containers (lists and maps). Note: a flex map must use string keys.
  static const Flex = 13;

  /// < Variable sized vector of Bool values (note: each value is one byte)
  static const BoolVector = 22;

  /// < Variable sized vector of Byte values (8-bit integers)
  static const ByteVector = 23;

  /// < Variable sized vector of Short values (16-bit integers)
  static const ShortVector = 24;

  /// < Variable sized vector of Char values (16-bit characters)
  static const CharVector = 25;

  /// < Variable sized vector of Int values (32-bit integers)
  static const IntVector = 26;

  /// < Variable sized vector of Long values (64-bit integers)
  static const LongVector = 27;

  /// < Variable sized vector of Float values (32-bit floating point numbers)
  static const FloatVector = 28;

  /// < Variable sized vector of Double values (64-bit floating point numbers)
  static const DoubleVector = 29;

  /// < Variable sized vector of String values (UTF-8 encoded strings).
  static const StringVector = 30;

  /// < Variable sized vector of Date values (64-bit timestamp).
  static const DateVector = 31;

  /// < Variable sized vector of Date values (high precision 64-bit timestamp).
  static const DateNanoVector = 32;
}

int externalTypeToOBXExternalType(ExternalPropertyType type) {
  switch (type) {
    case ExternalPropertyType.int128:
      return OBXExternalPropertyType.Int128;
    case ExternalPropertyType.uuid:
      return OBXExternalPropertyType.Uuid;
    case ExternalPropertyType.uuidString:
      return OBXExternalPropertyType.UuidString;
    case ExternalPropertyType.uuidV4:
      return OBXExternalPropertyType.UuidV4;
    case ExternalPropertyType.uuidV4String:
      return OBXExternalPropertyType.UuidV4String;
    case ExternalPropertyType.decimal128:
      return OBXExternalPropertyType.Decimal128;
    case ExternalPropertyType.flexMap:
      return OBXExternalPropertyType.FlexMap;
    case ExternalPropertyType.flexVector:
      return OBXExternalPropertyType.FlexVector;
    case ExternalPropertyType.json:
      return OBXExternalPropertyType.Json;
    case ExternalPropertyType.bson:
      return OBXExternalPropertyType.Bson;
    case ExternalPropertyType.javaScript:
      return OBXExternalPropertyType.JavaScript;
    case ExternalPropertyType.jsonToNative:
      return OBXExternalPropertyType.JsonToNative;
    case ExternalPropertyType.int128Vector:
      return OBXExternalPropertyType.Int128Vector;
    case ExternalPropertyType.uuidVector:
      return OBXExternalPropertyType.UuidVector;
    case ExternalPropertyType.mongoId:
      return OBXExternalPropertyType.MongoId;
    case ExternalPropertyType.mongoIdVector:
      return OBXExternalPropertyType.MongoIdVector;
    case ExternalPropertyType.mongoTimestamp:
      return OBXExternalPropertyType.MongoTimestamp;
    case ExternalPropertyType.mongoBinary:
      return OBXExternalPropertyType.MongoBinary;
    case ExternalPropertyType.mongoRegex:
      return OBXExternalPropertyType.MongoRegex;
  }
}

/// A property type of an external system (e.g. another database) that has no default mapping to an ObjectBox type.
/// External property types numeric values start at 100 to avoid overlaps with ObjectBox's PropertyType.
/// (And if we ever support one of these as a primary type, we could share the numeric value?)
sealed class OBXExternalPropertyType {
  /// Not a real type: represents uninitialized state and can be used for forward compatibility.
  static const Unknown = 0;

  /// Representing type: ByteVector
  /// Encoding: 1:1 binary representation, little endian (16 bytes)
  static const Int128 = 100;

  /// A UUID (Universally Unique Identifier) as defined by RFC 9562.
  /// ObjectBox uses the UUIDv7 scheme (timestamp + random) to create new UUIDs.
  /// UUIDv7 is a good choice for database keys as it's mostly sequential and encodes a timestamp.
  /// However, if keys are used externally, consider UuidV4 for better privacy by not exposing any time information.
  /// Representing type: ByteVector
  /// Encoding: 1:1 binary representation (16 bytes)
  static const Uuid = 102;

  /// IEEE 754 decimal128 type, e.g. supported by MongoDB
  /// Representing type: ByteVector
  /// Encoding: 1:1 binary representation (16 bytes)
  static const Decimal128 = 103;

  /// UUID represented as a string of 36 characters, e.g. "019571b4-80e3-7516-a5c1-5f1053d23fff".
  /// For efficient storage, consider the Uuid type instead, which occupies only 16 bytes (20 bytes less).
  /// This type may still be a convenient alternative as the string type is widely supported and more human-readable.
  /// In accordance to standards, new UUIDs generated by ObjectBox use lowercase hexadecimal digits.
  /// Representing type: String
  static const UuidString = 104;

  /// A UUID (Universally Unique Identifier) as defined by RFC 9562.
  /// ObjectBox uses the UUIDv4 scheme (completely random) to create new UUIDs.
  /// Representing type: ByteVector
  /// Encoding: 1:1 binary representation (16 bytes)
  static const UuidV4 = 105;

  /// Like UuidString, but using the UUIDv4 scheme (completely random) to create new UUID.
  /// Representing type: String
  static const UuidV4String = 106;

  /// A key/value map; e.g. corresponds to a JSON object or a MongoDB document (although not keeping the key order).
  /// Unlike the Flex type, this must contain a map value (e.g. not a vector or a scalar).
  /// Representing type: Flex
  /// Encoding: Flex
  static const FlexMap = 107;

  /// A vector (aka list or array) of flexible elements; e.g. corresponds to a JSON array or a MongoDB array.
  /// Unlike the Flex type, this must contain a vector value (e.g. not a map or a scalar).
  /// Representing type: Flex
  /// Encoding: Flex
  static const FlexVector = 108;

  /// Placeholder (not yet used) for a JSON document.
  /// Representing type: String
  static const Json = 109;

  /// Placeholder (not yet used) for a BSON document.
  /// Representing type: ByteVector
  static const Bson = 110;

  /// JavaScript source code
  /// Representing type: String
  static const JavaScript = 111;

  /// A JSON string that is converted to a native representation in the external system.
  /// For example, a JSON object on the ObjectBox side (string) would be converted to an embedded document in MongoDB.
  /// It depends on the external system what kind of JSON structures is supported.
  /// For MongoDB, this is very flexible and allows (nested) objects, arrays, primitives, etc.
  /// Representing type: String
  static const JsonToNative = 112;

  /// A vector (array) of Int128 values
  static const Int128Vector = 116;

  /// A vector (array) of Uuid values
  static const UuidVector = 118;

  /// The 12-byte ObjectId type in MongoDB
  /// Representing type: ByteVector
  /// Encoding: 1:1 binary representation (12 bytes)
  static const MongoId = 123;

  /// A vector (array) of MongoId values
  static const MongoIdVector = 124;

  /// Representing type: Long
  /// Encoding: Two unsigned 32-bit integers merged into a 64-bit integer.
  static const MongoTimestamp = 125;

  /// Representing type: ByteVector
  /// Encoding: 3 zero bytes (reserved, functions as padding), fourth byte is the sub-type,
  /// followed by the binary data.
  static const MongoBinary = 126;

  /// Representing type: string vector with 2 elements (index 0: pattern, index 1: options)
  /// Encoding: 1:1 string representation
  static const MongoRegex = 127;
}

/// Flags to adjust sync client behavior.
sealed class OBXSyncFlags {
  /// Enable (rather extensive) logging on how IDs are mapped (local <-> global)
  static const DebugLogIdMapping = 1;

  /// If the client gets in a state that does not allow any further synchronization, this flag instructs Sync to
  /// keep local data nevertheless. While this preserves data, you need to resolve the situation manually.
  /// For example, you could backup the data and start with a fresh database.
  /// Note that the default behavior (this flag is not set) is to wipe existing data from all sync-enabled types and
  /// sync from scratch from the server.
  /// Client-only: setting this flag for Sync server has no effect.
  static const KeepDataOnSyncError = 2;

  /// Logs sync filter variables used for each client, e.g. values provided by JWT or the client's login message.
  static const DebugLogFilterVariables = 4;

  /// When set, remove operations will include the full object data in the TX log (REMOVE_OBJECT command).
  /// This allows sync filters to filter out remove operations based on the object content.
  /// Without this flag, remove operations only contain the object ID and cannot be filtered.
  /// Note: this increases the size of TX logs for remove operations.
  static const RemoveWithObjectData = 8;

  /// Enables debug logging of TX log processing.
  /// For now, this only has an effect on SyncClients (Sync Server has extensive debug logs already).
  static const DebugLogTxLogs = 16;

  /// Skips invalid (put object) operations in the TX log instead of failing.
  static const SkipInvalidTxOps = 32;

  /// Enables debug logging of Mesh Sync connections, e.g. discoveries, connects, disconnects and rejected peers
  /// (logged at info level, so release builds include them too).
  static const DebugLogMesh = 64;
}
