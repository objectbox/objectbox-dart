/*
 * Copyright 2018-2026 ObjectBox Ltd. All rights reserved.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/**
 * @defgroup c-sync ObjectBox Sync C API
 * @{
 */

// Single header file for the ObjectBox C Sync API.
// Check https://objectbox.io/sync/ for ObjectBox Sync.
//
// Naming conventions
// ------------------
// * methods: obx_sync_thing_action()
// * structs: OBX_sync_thing {}
//

#ifndef OBJECTBOX_SYNC_H
#define OBJECTBOX_SYNC_H

#include "objectbox.h"

#if defined(static_assert) || defined(__cplusplus)
static_assert(OBX_VERSION_MAJOR == 6 && OBX_VERSION_MINOR == 0 && OBX_VERSION_PATCH == 0,  // NOLINT
              "Versions of objectbox.h and objectbox-sync.h files do not match, please update");
#endif

#ifdef __cplusplus
extern "C" {
#endif

// NOLINTBEGIN(modernize-use-using)

//----------------------------------------------
// Sync (client)
//----------------------------------------------

struct OBX_sync;
typedef struct OBX_sync OBX_sync;

/// Specifies user-side credential types as well as server-side authenticator types.
/// Some credential types do not make sense as authenticators such as OBXSyncCredentialsType_USER_PASSWORD which
/// specifies a generic client-side credential type.
typedef enum {
    OBXSyncCredentialsType_NONE = 1,
    OBXSyncCredentialsType_SHARED_SECRET = 2,  ///< Deprecated, replaced by SHARED_SECRET_SIPPED
    OBXSyncCredentialsType_GOOGLE_AUTH = 3,
    OBXSyncCredentialsType_SHARED_SECRET_SIPPED = 4,  ///< Uses shared secret to create a hashed credential.
    OBXSyncCredentialsType_OBX_ADMIN_USER = 5,        ///< ObjectBox admin users (username/password)
    OBXSyncCredentialsType_USER_PASSWORD = 6,         ///< Generic credential type suitable for ObjectBox admin
                                                      ///< (and possibly others in the future)
    OBXSyncCredentialsType_JWT_ID = 7,      ///< JSON Web Token (JWT): an ID token that typically provides identity
                                            ///< information about the authenticated user.
    OBXSyncCredentialsType_JWT_ACCESS = 8,  ///< JSON Web Token (JWT): an access token that is used to access resources.
    OBXSyncCredentialsType_JWT_REFRESH = 9,  ///< JSON Web Token (JWT): a refresh token that is used to obtain a new
                                             ///< access token.
    OBXSyncCredentialsType_JWT_CUSTOM = 10,  ///< JSON Web Token (JWT): a token that is neither an ID, access,
                                             ///< nor refresh token.
} OBXSyncCredentialsType;

// TODO sync prefix
typedef enum {
    /// no updates by default, obx_sync_updates_request() must be called manually
    OBXRequestUpdatesMode_MANUAL = 0,

    /// same as calling obx_sync_updates_request(sync, TRUE)
    /// default mode unless overridden by obx_sync_request_updates_mode
    OBXRequestUpdatesMode_AUTO = 1,

    /// same as calling obx_sync_updates_request(sync, FALSE)
    OBXRequestUpdatesMode_AUTO_NO_PUSHES = 2
} OBXRequestUpdatesMode;

typedef enum {
    OBXSyncState_CREATED = 1,
    OBXSyncState_STARTED = 2,
    OBXSyncState_CONNECTED = 3,
    OBXSyncState_LOGGED_IN = 4,
    OBXSyncState_DISCONNECTED = 5,
    OBXSyncState_STOPPED = 6,
    OBXSyncState_DEAD = 7
} OBXSyncState;

typedef enum {
    OBXSyncCode_OK = 20,
    OBXSyncCode_REQ_REJECTED = 40,
    OBXSyncCode_CREDENTIALS_REJECTED = 43,
    OBXSyncCode_UNKNOWN = 50,
    OBXSyncCode_AUTH_UNREACHABLE = 53,
    OBXSyncCode_BAD_VERSION = 55,
    OBXSyncCode_CLIENT_ID_TAKEN = 61,
    OBXSyncCode_TX_VIOLATED_UNIQUE = 71,
} OBXSyncCode;

/// Sync-level error reporting codes, passed via obx_sync_listener_error().
typedef enum {
    /// Sync client received rejection of transaction writes due to missing permissions.
    /// Until reconnecting with new credentials client will run in receive-only mode.
    OBXSyncError_REJECT_TX_NO_PERMISSION = 1
} OBXSyncError;

typedef enum {
    OBXSyncObjectType_FlatBuffers = 1,
    OBXSyncObjectType_String = 2,
    OBXSyncObjectType_Raw = 3,
} OBXSyncObjectType;

typedef struct OBX_sync_change {
    obx_schema_id entity_id;
    const OBX_id_array* puts;
    const OBX_id_array* removals;
} OBX_sync_change;

typedef struct OBX_sync_change_array {
    const OBX_sync_change* list;
    size_t count;
} OBX_sync_change_array;

/// A single data object contained in a OBX_sync_msg_objects message.
typedef struct OBX_sync_object {
    OBXSyncObjectType type;
    uint64_t id;       ///< optional value that the application can use to identify the object (may be zero)
    const uint8_t* data;  ///< Pointer to object data, which is to be interpreted according to its type
    size_t size;       ///< Size of the object data (including the trailing \0 in case of OBXSyncObjectType_String)
} OBX_sync_object;

/// Incubating message that carries multiple data "objects" (e.g. FlatBuffers, strings, raw bytes).
/// Interpretation is up to the application. Does not involve any persistence or delivery guarantees at the moment.
typedef struct OBX_sync_msg_objects {
    const uint8_t* topic;
    size_t topic_size;  ///< topic is usually a string, but could also be binary (up to the application)
    const OBX_sync_object* objects;
    size_t count;
} OBX_sync_msg_objects;

/// An outgoing sync objects-message.
struct OBX_sync_msg_objects_builder;
typedef struct OBX_sync_msg_objects_builder OBX_sync_msg_objects_builder;

/// Called when connection is established
/// @param arg is a pass-through argument passed to the called API
typedef void OBX_sync_listener_connect(void* arg);

/// Called when connection is closed/lost
/// @param arg is a pass-through argument passed to the called API
typedef void OBX_sync_listener_disconnect(void* arg);

/// Called on successful login
/// @param arg is a pass-through argument passed to the called API
typedef void OBX_sync_listener_login(void* arg);

/// Called on a login failure
/// @param arg is a pass-through argument passed to the called API
/// @param code error code indicating why the login failed
typedef void OBX_sync_listener_login_failure(void* arg, OBXSyncCode code);

/// Called when synchronization is complete
/// @param arg is a pass-through argument passed to the called API
typedef void OBX_sync_listener_complete(void* arg);

/// Called when sync-level errors occur
/// @param arg is a pass-through argument passed to the called API
/// @param error error code indicating sync-level error events
typedef void OBX_sync_listener_error(void* arg, OBXSyncError error);

/// Called with fine grained sync changes (IDs of put and removed entities)
/// @param arg is a pass-through argument passed to the called API
typedef void OBX_sync_listener_change(void* arg, const OBX_sync_change_array* changes);

/// Called when a server time information is received on the client.
/// @param arg is a pass-through argument passed to the called API
/// @param timestamp_ns is timestamp in nanoseconds since Unix epoch
typedef void OBX_sync_listener_server_time(void* arg, int64_t timestamp_ns);

typedef void OBX_sync_listener_msg_objects(void* arg, const OBX_sync_msg_objects* msg_objects);

/// Flags to adjust sync client behavior.
typedef enum {
    /// Enable (rather extensive) logging on how IDs are mapped (local <-> global)
    OBXSyncFlags_DebugLogIdMapping = 1,

    /// If the client gets in a state that does not allow any further synchronization, this flag instructs Sync to
    /// keep local data nevertheless. While this preserves data, you need to resolve the situation manually.
    /// For example, you could backup the data and start with a fresh database.
    /// Note that the default behavior (this flag is not set) is to wipe existing data from all sync-enabled types and
    /// sync from scratch from the server.
    /// Client-only: setting this flag for Sync server has no effect.
    OBXSyncFlags_KeepDataOnSyncError = 2,

    /// Logs sync filter variables used for each client, e.g. values provided by JWT or the client's login message.
    OBXSyncFlags_DebugLogFilterVariables = 4,

    /// When set, remove operations will include the full object data in the TX log (REMOVE_OBJECT command).
    /// This allows sync filters to filter out remove operations based on the object content.
    /// Without this flag, remove operations only contain the object ID and cannot be filtered.
    /// Note: this increases the size of TX logs for remove operations.
    OBXSyncFlags_RemoveWithObjectData = 8,

    /// Enables debug logging of TX log processing.
    /// For now, this only has an effect on SyncClients (Sync Server has extensive debug logs already).
    OBXSyncFlags_DebugLogTxLogs = 16,

    /// Skips invalid (put object) operations in the TX log instead of failing.
    OBXSyncFlags_SkipInvalidTxOps = 32,

    /// Enables debug logging of Mesh Sync connections, e.g. discoveries, connects, disconnects and rejected peers
    /// (logged at info level, so release builds include them too).
    OBXSyncFlags_DebugLogMesh = 64,
} OBXSyncFlags;

//----------------------------------------------
// Sync Client Options
//----------------------------------------------

struct OBX_sync_options;
typedef struct OBX_sync_options OBX_sync_options;

/// Creates a sync client options object, which is used to configure and create a sync client.
/// The options must be used with obx_sync_create() to create a sync client.
/// @param store the store to sync; a store can only have one sync client associated with it.
/// @returns NULL if the options could not be created (e.g. store is NULL)
OBX_C_API OBX_sync_options* obx_sync_opt(OBX_store* store);

/// Adds a server URL to the sync options; at least one URL must be added before opening the sync client.
/// Passing multiple URLs allows high availability and load balancing (i.e. using a ObjectBox Sync Server Cluster).
/// A random URL is selected for each connection attempt.
OBX_C_API obx_err obx_sync_opt_add_url(OBX_sync_options* opt, const char* url);

/// Adds an SSL certificate path to the sync options.
/// This allows to pass SSL certificate paths referring to the local file system.
/// Example use cases are using self-signed certificates in a local development environment and custom CAs.
OBX_C_API obx_err obx_sync_opt_add_cert_path(OBX_sync_options* opt, const char* cert_path);

/// Sets sync flags to adjust sync behavior; see OBXSyncFlags for available flags.
/// Combine multiple flags using bitwise OR.
OBX_C_API obx_err obx_sync_opt_flags(OBX_sync_options* opt, uint32_t flags);

/// Sets the initial estimated number of objects that differ between the client and the server for resyncs;
/// see obx_sync_resync_assumed_changes() for details.
/// Note: this is an advanced optimization, which users typically do not need to set (the default fits most cases).
/// @param count the estimated number of differing objects (> 0); 200 by default
/// @returns OBX_ERROR_ILLEGAL_ARGUMENT if count is 0
OBX_C_API obx_err obx_sync_opt_resync_assumed_changes(OBX_sync_options* opt, uint32_t count);

struct OBX_mesh_options;
typedef struct OBX_mesh_options OBX_mesh_options;

/// Attaches a mesh sync configuration to the sync options (see "Mesh Sync" section, e.g. obx_mesh_opt()).
/// When the sync client is created (obx_sync_create()), a mesh sync is created from this configuration and attached
/// to the client; it starts and stops together with the client. Use obx_sync_mesh() to query the running mesh.
/// Note: the given mesh options are always freed by this function, including when an error occurs.
/// @param mesh_opt required mesh options created via obx_mesh_opt()
OBX_C_API obx_err obx_sync_opt_mesh(OBX_sync_options* opt, OBX_mesh_options* mesh_opt);

/// Creates a sync client with the given options.
/// This does not initiate any connection attempts yet: call obx_sync_start() to do so.
/// Before obx_sync_start(), you must configure credentials via obx_sync_credentials.
/// By default, a sync client automatically receives updates from the server once login succeeded.
/// To configure this differently, call obx_sync_request_updates_mode() with the wanted mode.
/// Note: the given options are always freed by this function, including when an error occurs.
/// @param opt required parameter holding the sync options (at least one URL must be set)
/// @returns NULL if the operation failed, see functions like obx_last_error_code() to get error details
OBX_C_API OBX_sync* obx_sync_create(OBX_sync_options* opt);

/// Frees the sync options object.
/// Note: Only free *unused* options, obx_sync_create() frees the options internally.
OBX_C_API void obx_sync_opt_free(OBX_sync_options* opt);

//----------------------------------------------
// Sync Client Creation (convenience functions)
//----------------------------------------------

/// Creates a sync client associated with the given store and sync server URL.
/// This does not initiate any connection attempts yet: call obx_sync_start() to do so.
/// Before obx_sync_start(), you must configure credentials via obx_sync_credentials.
/// By default, a sync client automatically receives updates from the server once login succeeded.
/// To configure this differently, call obx_sync_request_updates_mode() with the wanted mode.
OBX_C_API OBX_sync* obx_sync(OBX_store* store, const char* server_url);

/// Creates a sync client associated with the given store and a list of sync server URLs (minimum: one URL).
/// Passing multiple URLs allows high availability and load balancing (i.e. using a ObjectBox Sync Server Cluster).
/// A random URL is selected for each connection attempt.
/// For general details, see obx_sync()
OBX_C_API OBX_sync* obx_sync_urls(OBX_store* store, const char* const server_urls[], size_t server_urls_count);

/// Creates a sync client associated with the given store, sync server URLs and SSL certificate paths.
/// Like obx_sync_urls(), but also allows to pass SSL certificate paths referring to the local file system.
/// Example use cases are using self-signed certificates in a local development environment and custom CAs.
OBX_C_API OBX_sync* obx_sync_certs(OBX_store* store, const char* const server_urls[], size_t server_urls_count,
                                   const char* const cert_paths[], size_t cert_paths_count);

/// Stops and closes (deletes) the sync client, freeing its resources.
OBX_C_API obx_err obx_sync_close(OBX_sync* sync);

/// Adds or replaces a sync filter variable value for the given name to the sync client.
/// Eventually existing values for the same name are replaced.
/// Client filter variables can be used in server-side sync filters to filter out objects that do not match the filter.
/// Filter variables can be set in two states:
///  1) Added before login, e.g. before obx_sync_start() or setting credentials (no "apply" activation required).
///  2) After a login, updates to sync filter variables are staged and are "pending" until
///     obx_sync_filter_variables_apply() is called.
/// @param name non-NULL name of the filter variable
/// @param value non-NULL value of the filter variable
OBX_C_API obx_err obx_sync_filter_variables_put(OBX_sync* sync, const char* name, const char* value);

/// Removes a previously added sync filter variable value.
/// If used after login, see obx_sync_filter_variables_put() for notes about obx_sync_filter_variables_apply().
OBX_C_API obx_err obx_sync_filter_variables_remove(OBX_sync* sync, const char* name);

/// Removes all previously added sync filter variable values.
/// If used after login, see obx_sync_filter_variables_put() for notes about obx_sync_filter_variables_apply().
OBX_C_API obx_err obx_sync_filter_variables_remove_all(OBX_sync* sync);

/// Applies all pending filter variable updates (from put/remove filter variables calls).
/// If the client is connected and the variables changed, it reconnects to apply them,
/// which re-syncs its data according to the new variables (objects not changed are kept).
/// If the client is not connected, the updated variables will be included in the next login message.
OBX_C_API obx_err obx_sync_filter_variables_apply(OBX_sync* sync);

/// Sets credentials to authenticate the client with the server.
/// Any credentials that were set before are replaced;
/// if you want to pass multiple credentials, use obx_sync_credentials_add() instead.
/// If the client was waiting for credentials, this can trigger a reconnection/login attempt.
/// @param type See OBXSyncCredentialsType for available options.
///        The accepted OBXSyncCredentials type depends on your sync-server configuration.
/// @param data may be NULL in combination with OBXSyncCredentialsType_NONE
OBX_C_API obx_err obx_sync_credentials(OBX_sync* sync, OBXSyncCredentialsType type, const uint8_t* data, size_t size);

/// Set username/password credentials to authenticate the client with the server.
/// This is suitable for OBXSyncCredentialsType_OBX_ADMIN_USER and OBXSyncCredentialsType_USER_PASSWORD credential
/// types. Use obx_sync_credentials() for other credential types.
/// @param type should be OBXSyncCredentialsType_OBX_ADMIN_USER or OBXSyncCredentialsType_USER_PASSWORD
/// @returns OBX_ERROR_ILLEGAL_ARGUMENT if credential type does not support username/password authentication.
OBX_C_API obx_err obx_sync_credentials_user_password(OBX_sync* sync, OBXSyncCredentialsType type, const char* username,
                                                     const char* password);

/// For authentication with multiple credentials, collect credentials by calling this function multiple times.
/// When adding the last credentials element, the "complete" flag must be set to true.
/// When completed, it will "activate" the collected credentials and replace any previously set credentials and
/// potentially trigger a reconnection/login attempt.
/// @param type See OBXSyncCredentialsType for available options.
///        The accepted OBXSyncCredentials type depends on your sync-server configuration.
/// @param data non-NULL (OBXSyncCredentialsType_NONE is not allowed)
/// @param complete set to true when adding the last credentials element to activate the set of credentials
OBX_C_API obx_err obx_sync_credentials_add(OBX_sync* sync, OBXSyncCredentialsType type, const uint8_t* data, size_t size,
                                           bool complete);

/// For authentication with multiple credentials, collect credentials by calling this function multiple times.
/// When adding the last credentials element, the "complete" flag must be set to true.
/// When completed, it will "activate" the collected credentials and replace any previously set credentials and
/// potentially trigger a reconnection/login attempt.
/// @param type See OBXSyncCredentialsType for available options.
///        The accepted OBXSyncCredentials type depends on your sync-server configuration.
/// @param username non-NULL
/// @param password non-NULL
/// @param complete set to true when adding the last credentials element to activate the set of credentials
OBX_C_API obx_err obx_sync_credentials_add_user_password(OBX_sync* sync, OBXSyncCredentialsType type,
                                                         const char* username, const char* password, bool complete);

/// Configures the maximum number of outgoing TX messages that can be sent without an ACK from the server.
/// @returns OBX_ERROR_ILLEGAL_ARGUMENT if value is not in the range 1-20
OBX_C_API obx_err obx_sync_max_messages_in_flight(OBX_sync* sync, int value);

/// Triggers a reconnection attempt immediately.
/// By default, an increasing backoff interval is used for reconnection attempts.
/// But sometimes the user of this API has additional knowledge and can initiate a reconnection attempt sooner.
/// @return OBX_SUCCESS if a reconnect could be triggered, OBX_NO_SUCCESS if not, or an error code in exceptional cases.
OBX_C_API obx_err obx_sync_trigger_reconnect(OBX_sync* sync);

/// Sets the interval in which the client sends "heartbeat" messages to the server, keeping the connection alive.
/// To detect disconnects early on the client side, you can also use heartbeats with a smaller interval.
/// Use with caution, setting a low value (i.e. sending heartbeat very often) may cause an excessive network usage
/// as well as high server load (with many clients).
/// @param interval_ms interval in milliseconds; the default value is between 4 and 5 minutes.
/// @returns OBX_ERROR_ILLEGAL_ARGUMENT if value is not in the allowed range, e.g. larger than the maximum (1 500 000).
OBX_C_API obx_err obx_sync_heartbeat_interval(OBX_sync* sync, uint64_t interval_ms);

/// Triggers the heartbeat sending immediately. This lets you check the network connection at any time.
/// @see obx_sync_heartbeat_interval()
OBX_C_API obx_err obx_sync_send_heartbeat(OBX_sync* sync);

/// Switches operation mode that's initialized after successful login
/// Must be called before obx_sync_start() (returns OBX_ERROR_ILLEGAL_STATE if it was already started)
OBX_C_API obx_err obx_sync_request_updates_mode(OBX_sync* sync, OBXRequestUpdatesMode mode);

// TODO add along with the flag values and obx_sync_server_flags()
// Can be called before or after obx_sync_start()
// OBX_C_API obx_err obx_sync_flags(OBX_sync* sync, uint32_t flags);

/// Once the sync client is configured, you can "start" it to initiate synchronization.
/// This method triggers communication in the background and will return immediately.
/// If the synchronization destination is reachable, this background thread will connect to the server,
/// log in (authenticate) and, depending on "update request mode", start syncing data.
/// If the device, network or server is currently offline, connection attempts will be retried later using
/// increasing backoff intervals.
OBX_C_API obx_err obx_sync_start(OBX_sync* sync);

/// Stops this sync client and thus stopping the synchronization. Does nothing if it is already stopped.
OBX_C_API obx_err obx_sync_stop(OBX_sync* sync);

/// Gets the current state of the sync client (0 on error, e.g. given sync was NULL)
OBX_C_API OBXSyncState obx_sync_state(OBX_sync* sync);

/// Waits for the sync client to get into the given state or until the given timeout is reached.
/// For an asynchronous alternative, please check the listeners.
/// @param timeout_millis Must be greater than 0
/// @returns OBX_SUCCESS if the LOGGED_IN state has been reached within the given timeout
/// @returns OBX_TIMEOUT if the given timeout was reached before a relevant state change was detected.
///          Note: obx_last_error_code() is not set.
/// @returns OBX_NO_SUCCESS if a state was reached within the given timeout that is unlikely to result in a
///          successful login, e.g. "disconnected". Note: obx_last_error_code() is not set.
OBX_C_API obx_err obx_sync_wait_for_logged_in_state(OBX_sync* sync, uint64_t timeout_millis);

/// Request updates from the server since we last synced our database.
/// @param subscribe_for_pushes keep sending us future updates as they come in.
/// This should only be called in "logged in" state and there are no delivery guarantees given.
/// @returns OBX_SUCCESS if the request was likely sent (e.g. the sync client is in "logged in" state)
/// @returns OBX_NO_SUCCESS if the request was not sent (and will not be sent in the future).
///          Note: obx_last_error_code() is not set.
OBX_C_API obx_err obx_sync_updates_request(OBX_sync* sync, bool subscribe_for_pushes);

/// Cancel updates from the server (once received, the server stops sending updates).
/// The counterpart to obx_sync_updates_request().
/// This should only be called in "logged in" state and there are no delivery guarantees given.
/// @returns OBX_SUCCESS if the request was likely sent (e.g. the sync client is in "logged in" state)
/// @returns OBX_NO_SUCCESS if the request was not sent (and will not be sent in the future).
///          Note: obx_last_error_code() is not set.
OBX_C_API obx_err obx_sync_updates_cancel(OBX_sync* sync);

/// Count the number of messages in the outgoing queue, i.e. those waiting to be sent to the server.
/// @param limit pass 0 to count all messages without any limitation or a lower number that's enough for your app logic.
/// @note This call uses a (read) transaction internally: 1) it's not just a "cheap" return of a single number.
///       While this will still be fast, avoid calling this function excessively.
///       2) the result follows transaction view semantics, thus it may not always match the actual value.
OBX_C_API obx_err obx_sync_outgoing_message_count(OBX_sync* sync, uint64_t limit, uint64_t* out_count);

/// Experimental. This API is likely to be replaced/removed in a future version.
/// Quickly bring our database up-to-date in a single transaction, without transmitting all the history.
/// Good for initial sync of new clients.
/// For clients with existing data, consider obx_sync_resync(), which keeps local data and only transfers differences.
/// @returns OBX_SUCCESS if the request was likely sent (e.g. the sync client is in "logged in" state)
/// @returns OBX_NO_SUCCESS if the request was not sent (and will not be sent in the future).
///          Note: obx_last_error_code() is not set.
OBX_C_API obx_err obx_sync_full(OBX_sync* sync);

/// Requests a resync with the server: like a full sync, but the client keeps its local data and only the differences
/// are transferred (objects and relations are compared via their IDs and content hashes).
/// Use this e.g. if the client's data may have diverged from the server.
/// To ensure the server has all local changes first, the request is only sent once the outgoing queue is empty.
/// Note: building the request reads all synced objects, which may take a while for large databases
///       (it is done on the calling thread or on a sync thread once the outgoing queue is empty).
/// If the server does not support resync (older server versions) or the request would be too large,
/// the client falls back to a full sync, which first removes all local synced data.
/// Do not call this while holding a write transaction on the calling thread (the fallback writes).
/// @returns OBX_SUCCESS if the resync was requested (the sync client is in "logged in" state)
/// @returns OBX_NO_SUCCESS if the sync client is not logged in (no resync will be done).
///          Note: obx_last_error_code() is not set.
/// @returns another error code if building the request or the fallback failed (e.g. a database error)
OBX_C_API obx_err obx_sync_resync(OBX_sync* sync);

/// Sets the estimated number of objects that differ between the client and the server for resyncs
/// (obx_sync_resync() and resyncs after sync filter changes); the resync request is optimized for it.
/// Note: this is an advanced optimization, which users typically do not need to set (the default fits most cases).
/// A higher value results in a larger resync request, but less data sent back by the server;
/// a lower value results in a smaller request, but potentially more data sent back
/// (e.g. unchanged objects next to changed ones).
/// Takes effect with the next resync request built (also if a resync is already pending).
/// @param count the estimated number of differing objects (> 0); 200 by default
///        (or as set via obx_sync_opt_resync_assumed_changes())
/// @returns OBX_ERROR_ILLEGAL_ARGUMENT if count is 0
OBX_C_API obx_err obx_sync_resync_assumed_changes(OBX_sync* sync, uint32_t count);

/// Estimates the current server timestamp based on the last known server time and local steady clock.
/// @param out_timestamp_ns - unix timestamp in nanoseconds - may be set to zero if the last server's time is unknown.
OBX_C_API obx_err obx_sync_time_server(OBX_sync* sync, int64_t* out_timestamp_ns);

/// Returns the estimated difference between the server time and the local timestamp.
/// Equivalent to calculating obx_sync_time_server() - "current time" (nanos since epoch).
/// @param out_diff_ns time difference in nanoseconds; e.g. positive if server time is ahead of local time.
///                    Set to 0 if there has not been a server contact yet and thus the server's time is unknown.
OBX_C_API obx_err obx_sync_time_server_diff(OBX_sync* sync, int64_t* out_diff_ns);

/// Gets the protocol version this client uses.
OBX_C_API uint32_t obx_sync_protocol_version();

/// Gets the protocol version of the server after a connection is established (or attempted), zero otherwise.
OBX_C_API uint32_t obx_sync_protocol_version_server(OBX_sync* sync);

/// Start here to prepare an 'objects message'.
/// Use obx_sync_msg_objects_builder_add() to set at least one object and then call obx_sync_send_msg_objects() or
/// obx_sync_server_send_msg_objects() to initiate the sending process.
/// @param topic optional, application-specific message qualifier (may be NULL), usually a string but can also be binary
OBX_C_API OBX_sync_msg_objects_builder* obx_sync_msg_objects_builder(const uint8_t* topic, size_t topic_size);

/// Adds an object to the given message (builder). There must be at least one message before sending.
/// @param id an optional (pass 0 if you don't need it) value that the application can use to identify the object
OBX_C_API obx_err obx_sync_msg_objects_builder_add(OBX_sync_msg_objects_builder* message, OBXSyncObjectType type,
                                                   const uint8_t* data, size_t size, uint64_t id);

/// Free the given message if you end up not sending it. Sending frees it already so never call this after obx_*_send().
OBX_C_API obx_err obx_sync_msg_objects_builder_discard(OBX_sync_msg_objects_builder* message);

/// Sends the given 'objects message' from the client to the currently connected server.
/// @param message the prepared outgoing message; it will be freed along with any associated resources during this call
///        (regardless of the call's success/failure outcome).
/// @returns OBX_SUCCESS if the message was scheduled to be sent (no guarantees for actual sending/transmission given).
/// @returns OBX_NO_SUCCESS if the message was not sent (no error will be set).
/// @returns error code if an unexpected error occurred.
OBX_C_API obx_err obx_sync_send_msg_objects(OBX_sync* sync, OBX_sync_msg_objects_builder* message);

/// Set or overwrite a previously set 'connect' listener.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_connect(OBX_sync* sync, OBX_sync_listener_connect* listener, void* listener_arg);

/// Set or overwrite a previously set 'disconnect' listener.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_disconnect(OBX_sync* sync, OBX_sync_listener_disconnect* listener, void* listener_arg);

/// Set or overwrite a previously set 'login' listener.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_login(OBX_sync* sync, OBX_sync_listener_login* listener, void* listener_arg);

/// Set or overwrite a previously set 'login failure' listener.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_login_failure(OBX_sync* sync, OBX_sync_listener_login_failure* listener,
                                               void* listener_arg);

/// Set or overwrite a previously set 'complete' listener - notifies when the latest sync has finished.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_complete(OBX_sync* sync, OBX_sync_listener_complete* listener, void* listener_arg);

/// Set or overwrite a previously set 'change' listener - provides information about incoming changes.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_change(OBX_sync* sync, OBX_sync_listener_change* listener, void* listener_arg);

/// Set or overwrite a previously set 'serverTime' listener - provides current time updates from the sync-server.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_server_time(OBX_sync* sync, OBX_sync_listener_server_time* listener,
                                             void* listener_arg);

/// Set or overwrite a previously set 'objects message' listener to receive application specific data objects.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_msg_objects(OBX_sync* sync, OBX_sync_listener_msg_objects* listener,
                                             void* listener_arg);

/// Set or overwrite a previously set 'error' listener - provides information about occurred sync-level errors.
/// @param listener The callback to receive sync errors. Set to NULL to reset.
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API void obx_sync_listener_error(OBX_sync* sync, OBX_sync_listener_error* listener, void* listener_arg);

//----------------------------------------------
// Sync Stats
//----------------------------------------------

/// Stats counter type IDs as passed to obx_sync_stats_u64().
typedef enum {
    /// Total number of connects (u64)
    OBXSyncStats_connects = 1,

    /// Total number of successful logins (u64)
    OBXSyncStats_logins = 2,

    /// Total number of messages received (u64)
    OBXSyncStats_messagesReceived = 3,

    /// Total number of messages sent (u64)
    OBXSyncStats_messagesSent = 4,

    /// Total number of errors during message sending (u64)
    OBXSyncStats_messageSendFailures = 5,

    /// Total number of bytes received via messages.
    /// Note: this is measured on the application level and thus may not match e.g. the network level. (u64)
    OBXSyncStats_messageBytesReceived = 6,

    /// Total number of bytes sent via messages.
    /// Note: this is measured on the application level and thus may not match e.g. the network level.
    /// E.g. messages may be still enqueued so at least the timing will differ. (u64)
    OBXSyncStats_messageBytesSent = 7,

} OBXSyncStats;

/// Get u64 value for sync statistics.
/// @param counter_type the counter value to be read.
/// @param out_count receives the counter value.
/// @return OBX_SUCCESS if the counter has been successfully retrieved.
/// @return OBX_ERROR_ILLEGAL_ARGUMENT if counter_type is undefined.
OBX_C_API obx_err obx_sync_stats_u64(OBX_sync* sync, OBXSyncStats counter_type, uint64_t* out_count);

//----------------------------------------------
// Mesh Sync (peer-to-peer)
//----------------------------------------------

/// An opaque handle to a running mesh sync, obtained via obx_sync_mesh().
/// A mesh sync enables peer-to-peer (P2P) synchronization between sync clients without a central server.
/// The handle is owned by the sync client; it is valid as long as the sync client is not closed.
struct OBX_mesh;
typedef struct OBX_mesh OBX_mesh;

/// State of a mesh sync as returned by obx_mesh_state().
typedef enum {
    OBXMeshState_Created = 1,         ///< Created but not started yet
    OBXMeshState_Discovering = 2,     ///< Discovery is active (not enough peers connected yet)
    OBXMeshState_FullyConnected = 3,  ///< Fully connected (enough peers connected)
    OBXMeshState_Stopped = 4,         ///< Stopped
    OBXMeshState_Dead = 5,            ///< Stopped and being torn down
} OBXMeshState;

/// Creates a mesh sync options object used to configure a peer-to-peer mesh sync.
/// Pass it to obx_sync_opt_mesh() to attach it to a sync client; that call frees the options.
/// To configure, use the obx_mesh_opt_* functions; at least one network must be registered (typically done by an
/// ObjectBox platform SDK via obx_mesh_opt_network_internal()).
/// @param mesh_id the mesh network identifier (required); nodes with different IDs ignore each other.
/// @returns NULL if the options could not be created (e.g. if mesh_id is NULL)
OBX_C_API OBX_mesh_options* obx_mesh_opt(const char* mesh_id);

/// Frees the mesh options object.
/// Note: Only free *unused* options; obx_sync_opt_mesh() frees the options internally.
OBX_C_API void obx_mesh_opt_free(OBX_mesh_options* opt);

/// Internal function to register an internal mesh network (transport) implementation with the mesh options.
/// Networks are platform-specific (e.g. Android Nearby) and are created by specific ObjectBox platform SDKs.
/// @param network_internal an internal pointer to a mesh network interface.
///        Internal note: the pointer points to a std::shared_ptr<objectbox::sync::MeshNetworkInterface>.
OBX_C_API obx_err obx_mesh_opt_network_internal(OBX_mesh_options* opt, void* network_internal);

/// Sets the max number of simultaneous connections a peer can have to other peers (default: 3).
/// The default of 3 already provides mesh resilience through alternative paths.
/// 4 may give better fault tolerance, but at the cost of more radio activity (check if connections are stable).
/// Values above 4 are not recommended, as this causes more overhead without improving mesh quality significantly.
/// 2 is typically not recommended, unless you run into severe radio limitations with your devices and 3 connections.
/// 1 would be a rare special case if you only want to create pairs, not a mesh.
OBX_C_API obx_err obx_mesh_opt_max_connection_count(OBX_mesh_options* opt, size_t count);

/// Sets the backoff time in milliseconds before retrying a failed connection (default: 10000).
OBX_C_API obx_err obx_mesh_opt_backoff_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the backoff time in milliseconds between peer evictions (default: 30000).
/// When a newcomer requests a connection but we are full, we may evict one existing peer to make room
/// (e.g. if the newcomer has no connections yet, or would connect more peers within 2 hops).
/// This backoff prevents frequent evictions: after evicting, we wait this long before evicting again.
OBX_C_API obx_err obx_mesh_opt_eviction_backoff_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the seed for the random engine; 0 means use the current time (default: 0).
OBX_C_API obx_err obx_mesh_opt_random_seed(OBX_mesh_options* opt, int64_t seed);

/// Sets the timeout in milliseconds for a TX request from a peer before retrying from another (default: 5000).
OBX_C_API obx_err obx_mesh_opt_request_timeout_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the delay in milliseconds before advertising starts after the mesh sync starts (default: 2000).
/// Discovery always starts immediately; advertising is delayed to "stretch out" radio activity.
/// Google Nearby tends to be error-prone when doing "everything at once", so spreading helps.
OBX_C_API obx_err obx_mesh_opt_advertising_delay_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the base delay in milliseconds before retrying advertising after a network failed to start it (default: 5000).
/// A network may fail to start advertising (e.g. missing permissions); advertising is then retried with exponential
/// backoff (doubling up to obx_mesh_opt_advertising_retry_max_millis()) because permissions may be granted later at
/// runtime. Must be positive.
OBX_C_API obx_err obx_mesh_opt_advertising_retry_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the upper bound in milliseconds for the advertising retry backoff (default: 60000).
/// Must be >= the base delay set via obx_mesh_opt_advertising_retry_millis().
OBX_C_API obx_err obx_mesh_opt_advertising_retry_max_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the minimum delay in milliseconds between two outgoing connection attempts (default: 1000).
/// Also applied after starting discovery and after starting advertising, so the first connection attempt
/// is delayed too. Used to "stretch out" connecting instead of firing all connection requests at once.
OBX_C_API obx_err obx_mesh_opt_connect_delay_millis(OBX_mesh_options* opt, int32_t millis);

/// Sets the duration in seconds of the initial discovery phase (default: 30; 0 means never stop by time).
/// Typically longer than the standard duration to give a fresh node a better chance to find peers.
OBX_C_API obx_err obx_mesh_opt_initial_discovery_duration_seconds(OBX_mesh_options* opt, int32_t seconds);

/// Sets the duration in seconds of a standard (non-initial) discovery phase (default: 15; 0 means never stop by time).
/// After this time (or once fully connected), discovery is stopped to reduce radio contention.
OBX_C_API obx_err obx_mesh_opt_discovery_duration_seconds(OBX_mesh_options* opt, int32_t seconds);

/// Sets the pause in seconds between two discovery phases (default: 45).
/// After discovery is stopped, we wait this long before starting the next discovery phase
/// (unless we are still fully connected).
OBX_C_API obx_err obx_mesh_opt_discovery_pause_seconds(OBX_mesh_options* opt, int32_t seconds);

/// Sets the random +/- jitter in seconds applied to the discovery pause (default: 15; must be <= pause).
/// De-synchronizes multiple devices (avoids lock-step discovery phases across nodes). 0 disables jitter.
OBX_C_API obx_err obx_mesh_opt_discovery_pause_jitter_seconds(OBX_mesh_options* opt, int32_t seconds);

/// Sets the soft cap in KB for the total TX log payload batched into a single TxLogData message (default: 100).
/// When a peer requests multiple TX logs, we add logs until adding the next one would exceed this limit.
/// The default is kept moderate so a single message stays acceptable even on a slow Bluetooth fallback connection
/// (e.g. ~1 Mbps: 100 KB ~ 0.8s of transfer). A single TX log larger than this is still sent on its own.
OBX_C_API obx_err obx_mesh_opt_tx_log_batch_size_kb(OBX_mesh_options* opt, int32_t size_kb);

/// Sets the max number of TX logs to batch into a single TxLogData message (default: 1000).
/// Must be in the range (0, 100000] (the latter being the hard upper limit).
OBX_C_API obx_err obx_mesh_opt_tx_log_batch_max_count(OBX_mesh_options* opt, int32_t count);

/// Sets the maximum age in seconds of TX logs kept in the local mesh storage (default: 8 hours).
OBX_C_API obx_err obx_mesh_opt_tx_log_max_age_seconds(OBX_mesh_options* opt, int64_t seconds);

/// How a mesh node handles the census requests of other nodes (see obx_mesh_request_census()).
typedef enum {
    /// Answers requests with its diagnostics and passes them on to its other peers (default).
    OBXMeshCensusMode_On = 1,
    /// Does not answer (keeps its diagnostics to itself), but passes requests on and the reports of other nodes back;
    /// so, the nodes behind it still take part.
    OBXMeshCensusMode_ForwardOnly = 2,
    /// Drops requests: it does not answer, and nodes that are reachable only via this node are not reached.
    OBXMeshCensusMode_Off = 3,
} OBXMeshCensusMode;

/// Sets how this node handles the census requests of other nodes (default: OBXMeshCensusMode_On), e.g. to not reveal
/// its diagnostics to the mesh: reports include the peer ID prefixes of the node and its connected peers, its clock,
/// stats counters, and the ID, origin peer and time of its latest stored TX logs (no object data).
/// It does not affect the node's own census requests (obx_mesh_request_census()).
OBX_C_API obx_err obx_mesh_opt_census_mode(OBX_mesh_options* opt, OBXMeshCensusMode mode);

//----------------------------------------------
// Mesh network (custom transport)
//----------------------------------------------
// Experimental/internal API to implement a mesh transport in any language that speaks C (e.g. Swift or Dart),
// without touching ObjectBox internals: outbound calls (core -> transport) go through a versioned function table
// (OBX_mesh_network_functions), and inbound events (transport -> core) are fed via the obx_mesh_network_* event
// functions. This plays the role JNI plays for the Android Nearby transport. The ABI of this section may still
// change; like obx_mesh_opt_network_internal(), it is intended for ObjectBox platform SDKs.

/// Type of the transport behind a mesh network, as passed to obx_mesh_network_create().
/// Each transport implementation must use its own value.
/// Values below 1000 are reserved for ObjectBox internal transports;
/// custom (third-party) transports must use values of 1000 or above.
/// Transports built on this generic C mesh network API use values above 100
/// (values below that are built into the core, e.g. via the JNI bridge).
typedef enum {
    OBXMeshType_AndroidNearby = 1,  ///< Google Nearby Connections on Android (via the built-in JNI bridge)
    OBXMeshType_TestLocal = 100,    ///< In-process test transport (used by tests only)
    OBXMeshType_AppleNearby = 101,  ///< Google Nearby Connections on Apple platforms (on the C mesh network API)
} OBXMeshType;

/// An opaque handle to a callback-driven mesh network (a transport); see obx_mesh_network_create().
struct OBX_mesh_network;
typedef struct OBX_mesh_network OBX_mesh_network;

/// Callback to start the transport for the given mesh; guaranteed to be the first outbound call
/// (made once, when the mesh sync starts running).
/// The mesh ID scopes the transport to this mesh: derive any medium-specific scoping from it
/// (e.g. the Nearby transports use it as their service ID).
/// Radio activity itself starts later via func_start_advertising / func_start_discovery.
/// @param mesh_id the mesh ID as configured via obx_mesh_opt() (valid only during the call; copy if needed later)
typedef void OBX_mesh_network_func_start(const char* mesh_id, void* user_data);

/// Callback to start advertising this node so other peers can discover it.
/// Advertising start may fail asynchronously (e.g. missing permissions); report the outcome via
/// obx_mesh_network_advertising_result() once known (required if this callback returned true).
/// @param endpoint_info metadata to advertise (valid only during the call; copy if needed later)
/// @returns true if the start request was initiated (the actual outcome may still be reported asynchronously)
typedef bool OBX_mesh_network_func_start_advertising(const uint8_t* endpoint_info, size_t size, void* user_data);

/// Callback to stop advertising this node.
typedef void OBX_mesh_network_func_stop_advertising(void* user_data);

/// Callback to start discovering peers; report discoveries via obx_mesh_network_endpoint_found().
/// @returns true if the start request was initiated
typedef bool OBX_mesh_network_func_start_discovery(void* user_data);

/// Callback to stop discovering peers.
typedef void OBX_mesh_network_func_stop_discovery(void* user_data);

/// Callback to start an asynchronous connection attempt to the given endpoint.
/// Report the outcome via obx_mesh_network_connection_result() (or obx_mesh_network_connection_requested()
/// on an early failure to even request the connection).
/// @param endpoint_info our connection metadata to transmit to the endpoint (valid only during the call)
/// @returns true if the connection attempt was started
typedef bool OBX_mesh_network_func_connect(const char* endpoint_id, const uint8_t* endpoint_info, size_t size,
                                           void* user_data);

/// Callback to disconnect from the given endpoint.
typedef void OBX_mesh_network_func_disconnect(const char* endpoint_id, void* user_data);

/// Callback to send a message to the given (connected) endpoint.
/// The transport takes ownership of the given bytes regardless of the returned value: get the data via
/// obx_bytes_lazy_get() and free it via obx_bytes_lazy_free() once the data was handed to the transport
/// (this enables zero-copy sending of large TX logs, e.g. via stream payloads).
/// @returns true if the message was accepted for (asynchronous) sending
typedef bool OBX_mesh_network_func_send(const char* endpoint_id, OBX_bytes_lazy* bytes, void* user_data);

/// Callback to stop the transport and release transport-side resources (e.g. the reference held via user_data).
/// Guaranteed to be the last outbound call and to fire exactly once: from the mesh sync thread when the sync client
/// stops, or, if the sync client never started the network, from the thread releasing the last reference to the
/// network (see obx_mesh_network_free()). Inbound events fed after this call are ignored.
typedef void OBX_mesh_network_func_stop(void* user_data);

/// Struct of the mesh network transport callbacks (outbound calls: core -> transport). All members must be set.
/// Outbound callbacks are invoked sequentially from the mesh sync thread, never from within an inbound event
/// function (so a transport may hold its own lock while feeding events); the one exception is func_stop, which may
/// also fire from the thread releasing the network (see there). Outbound callbacks must not block for long:
/// dispatch to the transport's own queue/thread and return; report asynchronous outcomes via the
/// obx_mesh_network_* event functions (which are callable from any thread).
typedef struct OBX_mesh_network_functions {
    /// Must be initialized with sizeof(OBX_mesh_network_functions) to "version" the struct.
    /// This allows the library to detect older or newer versions and react properly.
    size_t version;

    OBX_mesh_network_func_start* func_start;
    OBX_mesh_network_func_start_advertising* func_start_advertising;
    OBX_mesh_network_func_stop_advertising* func_stop_advertising;
    OBX_mesh_network_func_start_discovery* func_start_discovery;
    OBX_mesh_network_func_stop_discovery* func_stop_discovery;
    OBX_mesh_network_func_connect* func_connect;
    OBX_mesh_network_func_disconnect* func_disconnect;
    OBX_mesh_network_func_send* func_send;
    OBX_mesh_network_func_stop* func_stop;
} OBX_mesh_network_functions;

/// Creates a callback-driven mesh network for the given transport; register it via obx_mesh_opt_network().
/// The returned handle holds one reference to the network; free it via obx_mesh_network_free() when the
/// transport wrapper is done with it (typically when the wrapper object is destroyed).
/// @param type the transport type; each transport implementation must use its own OBXMeshType value
/// @param msg_size_limit max size in bytes for a single plain message the transport can carry
///        (e.g. Android Nearby BYTES payloads: 1023 KB); must be positive
/// @param extended_msg_size_limit max size in bytes for a single large message the transport can carry via an
///        extended mechanism (e.g. a stream payload); must be >= msg_size_limit, or 0 if the transport has no
///        extended mechanism (large messages are then limited to msg_size_limit)
/// @param functions the outbound callbacks; the struct is copied, so it may be stack-allocated
/// @param user_data passed to all outbound callbacks; must stay valid until func_stop fires (the guaranteed last
///        outbound call), e.g. a retained reference to the transport object that func_stop releases.
///        Such a retained object must not (transitively) own the returned handle: a network that never ran fires
///        func_stop only once its last reference is released (see obx_mesh_network_free()), so that cycle would
///        never resolve (e.g. the Swift transport retains a separate holder, not the wrapper owning the handle).
/// @returns NULL if the network could not be created (e.g. invalid arguments; check obx_last_error_code())
OBX_C_API OBX_mesh_network* obx_mesh_network_create(OBXMeshType type, size_t msg_size_limit,
                                                    size_t extended_msg_size_limit,
                                                    const OBX_mesh_network_functions* functions, void* user_data);

/// Registers the given mesh network with the mesh options (the public sibling of
/// obx_mesh_opt_network_internal()). The options only add their own reference to the underlying network;
/// the given handle stays valid and must still be freed via obx_mesh_network_free().
/// A network can serve at most one sync client over its lifetime (it cannot restart once its client stopped it);
/// create a new network for each client (attaching a used network fails at sync client creation).
OBX_C_API obx_err obx_mesh_opt_network(OBX_mesh_options* opt, OBX_mesh_network* net);

/// Frees the given mesh network handle, releasing the transport wrapper's reference to the network.
/// A mesh sync using the network (via obx_mesh_opt_network()) keeps its own reference, so this is safe to call
/// while the sync client is still running; the underlying network is destroyed with the last reference.
/// If no sync client ever started the network, releasing the last reference fires func_stop (from the releasing
/// thread) so the transport can release its user_data reference.
/// Do not call any obx_mesh_network_* function with the handle after this call.
OBX_C_API void obx_mesh_network_free(OBX_mesh_network* net);

// Inbound event functions (transport -> core); thread-safe, callable from any transport thread/queue.
// Late events arriving after func_stop or after the sync client was closed are dropped gracefully
// (as long as the handle is valid).

/// Notifies the mesh sync that a peer endpoint was discovered (while discovery is active).
/// Only feed endpoints discovered for this network's own service: the service ID is a per-network constant
/// known to the transport only, so filtering foreign services (if the medium requires it) is the transport's job.
/// @param endpoint_info the metadata the endpoint advertises (valid only during the call)
OBX_C_API obx_err obx_mesh_network_endpoint_found(OBX_mesh_network* net, const char* endpoint_id,
                                                  const uint8_t* endpoint_info, size_t size);

/// Notifies the mesh sync that a previously discovered endpoint is no longer available.
OBX_C_API obx_err obx_mesh_network_endpoint_lost(OBX_mesh_network* net, const char* endpoint_id);

/// Checks whether a connection (initiated by us or by the peer) shall be accepted; the transport must then
/// accept or reject the connection accordingly. This is the one synchronous inbound call; it is cheap.
/// @param endpoint_info the metadata received from the endpoint: the endpoint's advertising info for an
///        outgoing connection (incoming == false), or its connection info for an incoming one (incoming == true)
/// @returns true if the connection shall be accepted; false to reject (also on errors, e.g. a closed client)
OBX_C_API bool obx_mesh_network_check_connection_request(OBX_mesh_network* net, const char* endpoint_id,
                                                         const uint8_t* endpoint_info, size_t size, bool incoming);

/// Notifies the mesh sync that a connection attempt concluded: the connection is now established (success)
/// or failed to establish.
OBX_C_API obx_err obx_mesh_network_connection_result(OBX_mesh_network* net, const char* endpoint_id, bool success);

/// Notifies the mesh sync that the connection to the given endpoint was lost/closed.
OBX_C_API obx_err obx_mesh_network_disconnected(OBX_mesh_network* net, const char* endpoint_id);

/// Delivers a message received from the given (connected) endpoint to the mesh sync.
/// The data is copied during the call.
OBX_C_API obx_err obx_mesh_network_message_received(OBX_mesh_network* net, const char* endpoint_id, const uint8_t* data,
                                                    size_t size);

/// Reports the asynchronous outcome of a func_start_advertising request. On failure, the mesh sync retries
/// advertising with exponential backoff (see obx_mesh_opt_advertising_retry_millis()).
/// Note: results are not correlated to individual start requests; e.g. with retries in play, a late result from
/// an earlier attempt is attributed to the latest one. This is fine while advertising is a per-network singleton;
/// if that ever changes, a correlation token needs to be added here.
/// @param error_message optional failure details for logging/diagnostics, e.g. "missing permission X";
///        may be NULL and is ignored on success; only read during the call (copy if needed)
OBX_C_API obx_err obx_mesh_network_advertising_result(OBX_mesh_network* net, bool success,
                                                      const char* error_message);

/// Reports the asynchronous outcome of a func_start_discovery request (currently informational only).
OBX_C_API obx_err obx_mesh_network_discovery_started(OBX_mesh_network* net, bool success);

/// Reports the asynchronous outcome of a func_connect request (whether the connection *request* was made;
/// the connection itself concludes via obx_mesh_network_connection_result()). A failure marks the connection
/// attempt as failed.
/// @param error_message optional failure details for logging/diagnostics, e.g. "radio is off";
///        may be NULL and is ignored on success; only read during the call (copy if needed)
OBX_C_API obx_err obx_mesh_network_connection_requested(OBX_mesh_network* net, const char* endpoint_id, bool success,
                                                        const char* error_message);

/// Reports the asynchronous outcome of a func_send request (currently informational only).
OBX_C_API obx_err obx_mesh_network_payload_sent(OBX_mesh_network* net, const char* endpoint_id, bool success);

/// Returns the mesh sync attached to the given sync client (configured via obx_sync_opt_mesh()).
/// The returned mesh sync is owned by the sync client; it is valid as long as the sync client is alive.
/// @returns NULL if no mesh sync is attached (no error is set in that case).
OBX_C_API OBX_mesh* obx_sync_mesh(OBX_sync* sync);

/// Gets the current state of the mesh sync (0 on error, e.g. if mesh is NULL).
OBX_C_API OBXMeshState obx_mesh_state(OBX_mesh* mesh);

/// Gets a human-readable string for the current mesh sync state (e.g. "Discovering").
/// The returned string is a static constant and remains valid; returns "" if mesh is NULL.
OBX_C_API const char* obx_mesh_state_string(OBX_mesh* mesh);

/// Returns the number of currently connected peers (0 on error, e.g. if mesh is NULL).
OBX_C_API size_t obx_mesh_connected_peer_count(OBX_mesh* mesh);

/// Requests an immediate retry of the network radios: advertising (bypassing the current retry backoff) and
/// discovery (restarting the current phase). Call this when conditions that may have prevented the radios from
/// starting have changed, e.g. the user just granted the required permissions. Thread-safe; the actual retry
/// happens on the mesh sync thread shortly after.
OBX_C_API obx_err obx_mesh_retry_networks(OBX_mesh* mesh);

/// Gets diagnostic data of this mesh node as JSON, e.g. to find separated groups of nodes: its peer ID prefix, state,
/// connected peers, its latest stored TX logs (their IDs; nodes with the same data have the same ones),
/// the stats counters and the known endpoints.
/// Meant for diagnostics only (e.g. to log or display it); the JSON structure may change.
/// It reads from the database: inside a transaction of the calling thread, it uses that one (and thus its view of the
/// data).
/// @returns NULL on error; the returned string is valid until the next call of this function on the same thread.
OBX_C_API const char* obx_mesh_diagnostics_json(OBX_mesh* mesh);

/// Called whenever new reports of a census arrived (see obx_mesh_request_census()), with the census so far.
/// Called by the mesh sync thread; return quickly, as it is blocked meanwhile.
/// Do not close the sync client (obx_sync_close()) or its store inside the listener: closing waits for the mesh sync
/// thread to end, which is the thread calling the listener.
/// It is not called anymore once obx_sync_close() returned. Until then, keep what it uses valid (e.g. user_data):
/// also after removing or replacing the listener, as a call may still be in progress on the mesh sync thread.
/// @param census_json the census as a JSON object; the same as "census" in obx_mesh_diagnostics_json(): all reports
///        received so far ("reports": per node its diagnostics, "hops" and "roundtripMillis"), and the nodes that are
///        known as a connected peer of some node, but did not report ("missingNodes").
///        Valid only during the call (copy it if needed later). Meant for diagnostics only; the JSON structure may
///        change.
/// @param user_data the user_data given to obx_mesh_request_census()
typedef void OBX_mesh_census_listener(const char* census_json, void* user_data);

/// Starts a census: asks all reachable mesh nodes (also via other nodes) for their diagnostics, e.g. to find separated
/// groups of nodes. Their reports arrive asynchronously, one by one; there is no "end" of a census, as the nodes are
/// not known in advance. Nodes may be missing, e.g. if a connection dropped on the way back; such results are partial.
/// Thread-safe; the request is sent from the mesh sync thread shortly after. If the last census started less than
/// 10 seconds ago, no new one is started (the listener is set nevertheless): the other nodes drop too frequent
/// requests of a node.
/// @param listener optional (may be NULL): called whenever new reports arrived, each time with the census so far
///        (so it may be called several times). It replaces the listener of the previous call (NULL: none) and is
///        used until the next call or obx_mesh_census_listener_remove().
///        In any case, obx_mesh_diagnostics_json() also has the census so far ("census").
/// @param user_data passed to the listener as is, e.g. to relate a call to your own context (may be NULL)
OBX_C_API obx_err obx_mesh_request_census(OBX_mesh* mesh, OBX_mesh_census_listener* listener, void* user_data);

/// Removes the listener given to obx_mesh_request_census() (if any); the census itself continues.
/// Thread-safe. Note: a call of the listener may still be in progress on the mesh sync thread when this returns; so
/// do not free what it uses (e.g. user_data) before obx_sync_close().
OBX_C_API obx_err obx_mesh_census_listener_remove(OBX_mesh* mesh);

//----------------------------------------------
// Mesh Sync Stats
//----------------------------------------------

/// Mesh stats counter type IDs as passed to obx_mesh_stats_u64(); useful for testing and diagnostics.
typedef enum {
    OBXMeshStats_peersDiscovered = 1,          ///< Number of peers discovered (compatible peers only)
    OBXMeshStats_peersConnected = 2,           ///< Number of peers connected
    OBXMeshStats_peersDisconnected = 3,        ///< Number of peers disconnected
    OBXMeshStats_peerConnectionsFailed = 4,    ///< Number of peer connection attempts that failed
    OBXMeshStats_peersLost = 5,                ///< Number of peers lost (no longer available after discovery)
    OBXMeshStats_messagesReceived = 6,         ///< Number of messages received
    OBXMeshStats_messagesSent = 7,             ///< Number of messages sent
    OBXMeshStats_txIdsAnnounced = 8,           ///< Number of TX IDs announced
    OBXMeshStats_txIdsRequested = 9,           ///< Number of TX IDs requested (sent in TxLogRequest messages)
    OBXMeshStats_txIdsReceived = 10,           ///< Number of TX IDs received
    OBXMeshStats_txLogsSent = 11,              ///< Number of TX logs sent (in TxLogData messages)
    OBXMeshStats_txLogsReceived = 12,          ///< Number of TX logs received and stored (from TxLogData messages)
    OBXMeshStats_txLogsApplied = 13,           ///< Number of TX logs applied to the local DB
    OBXMeshStats_protocolErrors = 14,          ///< Number of protocol errors
    OBXMeshStats_generalErrors = 15,           ///< Number of general errors
    OBXMeshStats_peersEvicted = 16,            ///< Number of peers evicted to make room (newcomers, switches)
    OBXMeshStats_selfDiscoveriesIgnored = 17,  ///< Number of discoveries of our own peer ID prefix that were ignored
    OBXMeshStats_incompatiblePeers = 18,       ///< Number of peers rejected due to incompatible protocol version
    OBXMeshStats_txSentToServerReceived = 19,  ///< Number of TX IDs received in "sent to server" messages
    OBXMeshStats_txSentToServerSent = 20,      ///< Number of TX IDs propagated in "sent to server" messages
} OBXMeshStats;

/// Gets a u64 value for mesh sync statistics.
/// @param counter_type the counter value to be read.
/// @param out_count receives the counter value.
/// @return OBX_SUCCESS if the counter has been successfully retrieved.
/// @return OBX_ERROR_ILLEGAL_ARGUMENT if mesh or out_count is NULL, or if counter_type is undefined.
OBX_C_API obx_err obx_mesh_stats_u64(OBX_mesh* mesh, OBXMeshStats counter_type, uint64_t* out_count);

struct OBX_sync_server;
typedef struct OBX_sync_server OBX_sync_server;

/// Prepares an ObjectBox Sync Server to run within your application (embedded server) at the given URI.
/// Note that you need a special sync edition, which includes the server components. Check https://objectbox.io/sync/.
/// This call opens a store with the given options (also see obx_store_open()).
/// The server's store is tied to the server itself and is closed when the server is closed.
/// Before actually starting the server via obx_sync_server_start(), you can configure:
/// - accepted credentials via obx_sync_server_credentials() (always required)
/// - SSL certificate info via obx_sync_server_certificate_path() (required if you use wss)
/// \note The model given via store_options is also used to verify the compatibility of the models presented by clients.
///       E.g. a client with an incompatible model will be rejected during login.
/// @param store_options Options for the server's store.
///        It is freed automatically (same as with obx_store_open()) - don't use or free it afterwards.
/// @param url The URL (following the pattern "protocol://IP:port") the server should listen on.
///        Supported \b protocols are "ws" (WebSockets) and "wss" (secure WebSockets).
///        To use the latter ("wss"), you must also call obx_sync_server_certificate_path().
///        To bind to all available \b interfaces, including those that are available from the "outside", use 0.0.0.0 as
///        the IP. On the other hand, "127.0.0.1" is typically (may be OS dependent) only available on the same device.
///        If you do not require a fixed \b port, use 0 (zero) as a port to tell the server to pick an arbitrary port
///        that is available. The port can be queried via obx_sync_server_port() once the server was started.
///        \b Examples: "ws://0.0.0.0:9999" could be used during development (WS no certificate config needed),
///        while in a production system, you may want to use WSS and a specific IP for security reasons.
/// @see obx_store_open()
/// @returns NULL if server could not be created (e.g. the store could not be opened, bad URL, etc.)
OBX_C_API OBX_sync_server* obx_sync_server(OBX_store_options* store_options, const char* url);

/// Like obx_sync_server(), but retrieves its options for the Sync Server from the given FlatBuffers options.
/// @param flat_options FlatBuffers serialized options for the server (start of the bytes buffer, not the "table").
/// @param flat_options_size Size of the FlatBuffers serialized options.
OBX_C_API OBX_sync_server* obx_sync_server_from_flat_options(OBX_store_options* store_options, const uint8_t* flat_options,
                                                             size_t flat_options_size);

/// Stops and closes (deletes) the sync server, freeing its resources.
/// This includes the store associated with the server; it gets closed and must not be used anymore after this call.
OBX_C_API obx_err obx_sync_server_close(OBX_sync_server* server);

/// Gets the store this server uses. This is owned by the server and must NOT be closed manually with obx_store_close().
OBX_C_API OBX_store* obx_sync_server_store(OBX_sync_server* server);

/// Sets SSL certificate for the server to use. Use before obx_sync_server_start().
OBX_C_API obx_err obx_sync_server_certificate_path(OBX_sync_server* server, const char* certificate_path);

/// Sets credentials for the server to accept. Use before obx_sync_server_start().
/// @param data may be NULL in combination with OBXSyncCredentialsType_NONE
OBX_C_API obx_err obx_sync_server_credentials(OBX_sync_server* server, OBXSyncCredentialsType type, const uint8_t* data,
                                              size_t size);

/// Enables authenticator for server. Can be called multiple times. Use before obx_sync_server_start().
/// Use obx_sync_server_credentials() for authenticators which requires additional credentials data (i.e. Google Auth
/// and shared secrets authenticators).
/// @param type should be one of the available authentications, it should not be OBXSyncCredentialsType_USER_PASSWORD.
OBX_C_API obx_err obx_sync_server_enable_auth(OBX_sync_server* server, OBXSyncCredentialsType type);

/// Sets the number of worker threads. Use before obx_sync_server_start().
/// @param thread_count The default is "0" which is hardware dependent, e.g. a multiple of CPU "cores".
OBX_C_API obx_err obx_sync_server_worker_threads(OBX_sync_server* server, int thread_count);

/// Sets a maximum size for sync history entries to limit storage: old entries are removed to stay below this limit.
/// Deleting older history entries may require clients to do a full sync if they have not contacted the server for
/// a certain time.
/// @param max_in_kb Once this maximum size is reached, old history entries are deleted (default 0: no limit).
/// @param target_in_kb If this value is non-zero, the deletion of old history entries is extended until reaching this
///                     target (lower than the maximum) allowing deletion "batching", which may be more efficient.
///                     If zero, the deletion already stops when reaching the max size (or lower).
OBX_C_API obx_err obx_sync_server_history_max_size_in_kb(OBX_sync_server* server, uint64_t max_in_kb,
                                                         uint64_t target_in_kb);

/// Configures the cluster ID for the given embedded server (the cluster feature must be enabled).
/// @param id A user defined string to identify the cluster (all cluster peer must share the same ID).
OBX_C_API obx_err obx_sync_server_cluster_id(OBX_sync_server* server, const char* id);

/// Adds a remote cluster peer that can be connected to using the given URL and credentials.
/// Call this method multiple times to add multiple peers (at least 2 times for a cluster of 3).
/// @param url URL to the remote cluster peer used to connect it.
/// @param flags For now, always pass 0.
/// @param credentials the credentials provided to the remote peer to login (it must match the remote's configuration).
///        May be NULL in combination with OBXSyncCredentialsType_NONE.
OBX_C_API obx_err obx_sync_server_add_cluster_peer(OBX_sync_server* server, const char* url,
                                                   OBXSyncCredentialsType credentials_type, const uint8_t* credentials,
                                                   size_t credentials_size, uint32_t flags);

/// Enables schema version validation for clients during login; must be called before start.
/// Strict validation rejects clients during login that use different schema versions.
OBX_C_API obx_err obx_sync_server_client_schema_validation_strict(OBX_sync_server* server);

/// Set or overwrite a previously set 'change' listener - provides information about incoming changes.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API obx_err obx_sync_server_listener_change(OBX_sync_server* server, OBX_sync_listener_change* listener,
                                                  void* listener_arg);

/// Set or overwrite a previously set 'objects message' listener to receive application specific data objects.
/// @param listener set NULL to reset
/// @param listener_arg is a pass-through argument passed to the listener
OBX_C_API obx_err obx_sync_server_listener_msg_objects(OBX_sync_server* server, OBX_sync_listener_msg_objects* listener,
                                                       void* listener_arg);

/// After the sync server is fully configured (e.g. credentials), this will actually start the server.
/// Once this call returns, the server is ready to accept client connections. Also, port and URL will be available.
OBX_C_API obx_err obx_sync_server_start(OBX_sync_server* server);

/// Stops this sync server. Does nothing if it is already stopped.
OBX_C_API obx_err obx_sync_server_stop(OBX_sync_server* server);

/// Whether the server is up and running.
OBX_C_API bool obx_sync_server_running(OBX_sync_server* server);

/// Returns a URL this server is listening on, including the bound port (see obx_sync_server_port()).
/// The returned char* is valid until another call to obx_sync_server_url() or the server is closed.
OBX_C_API const char* obx_sync_server_url(OBX_sync_server* server);

/// Returns a port this server listens on. This is especially useful if the port was assigned arbitrarily
/// (a "0" port was used in the URL given to obx_sync_server()).
OBX_C_API uint16_t obx_sync_server_port(OBX_sync_server* server);

/// Returns the number of clients connected to this server.
OBX_C_API uint64_t obx_sync_server_connections(OBX_sync_server* server);

//----------------------------------------------
// Sync Server Stats
//----------------------------------------------

/// Stats counter type IDs as passed to obx_sync_server_stats_u64() (for u64 values) and obx_sync_server_stats_f64()
/// (for double (f64) values).
typedef enum {
    /// Total number of client connections established (u64)
    OBXSyncServerStats_connects = 1,

    /// Total number of messages received from clients (u64)
    OBXSyncServerStats_messagesReceived = 2,

    /// Total number of messages sent to clients (u64)
    OBXSyncServerStats_messagesSent = 3,

    /// Total number of bytes received from clients via messages. (u64)
    /// Note: this is measured on the application level and thus may not match e.g. the network level.
    OBXSyncServerStats_messageBytesReceived = 4,

    /// Total number of bytes sent to clients via messages. (u64)
    /// Note: this is measured on the application level and thus may not match e.g. the network level.
    /// E.g. messages may be still enqueued so at least the timing will differ.
    OBXSyncServerStats_messageBytesSent = 5,

    /// Full syncs performed (u64)
    OBXSyncServerStats_fullSyncs = 6,

    /// Processing was aborted due to clients disconnected (u64)
    OBXSyncServerStats_disconnectAborts = 7,

    /// Total number of client transactions applied (u64)
    OBXSyncServerStats_clientTxsApplied = 8,

    /// Total size in bytes of client transactions applied (u64)
    OBXSyncServerStats_clientTxBytesApplied = 9,

    /// Total size in number of operations of transactions applied (u64)
    OBXSyncServerStats_clientTxOpsApplied = 10,

    /// Total number of local (server initiated) transactions applied (u64)
    OBXSyncServerStats_localTxsApplied = 11,

    /// AsyncQ committed TXs (u64)
    OBXSyncServerStats_asyncDbCommits = 12,

    /// Total number of skipped transactions duplicates (have been already applied before) (u64)
    OBXSyncServerStats_skippedTxDups = 13,

    /// Total number of login successes (u64)
    OBXSyncServerStats_loginSuccesses = 14,

    /// Total number of login failures (u64)
    OBXSyncServerStats_loginFailures = 15,

    /// Total number of login failures due to bad user credentials (u64)
    OBXSyncServerStats_loginFailuresUserBadCredentials = 16,

    /// Total number of login failures due to authenticator not available (u64)
    OBXSyncServerStats_loginFailuresAuthUnavailable = 17,

    /// Total number of login failures due to user has no permissions (u64)
    OBXSyncServerStats_loginFailuresUserNoPermission = 18,

    /// Total number of errors during message sending (u64)
    OBXSyncServerStats_messageSendFailures = 19,

    /// Total number of protocol errors; e.g. offending clients (u64)
    OBXSyncServerStats_errorsProtocol = 20,

    /// Total number of errors in message handlers (u64)
    OBXSyncServerStats_errorsInHandlers = 21,

    /// Total number of times a client has been disconnected due to heart failure (u64)
    OBXSyncServerStats_heartbeatFailures = 22,

    /// Total number of received client heartbeats (u64)
    OBXSyncServerStats_heartbeatsReceived = 23,

    /// Total APPLY_TX messages HistoryPusher has sent out (u64)
    OBXSyncServerStats_historicUpdateTxsSent = 24,

    /// Total APPLY_TX messages newDataPusher has sent out (u64)
    OBXSyncServerStats_newUpdateTxsSent = 25,

    /// Total number of messages received from clients (u64)
    OBXSyncServerStats_forwardedMessagesReceived = 26,

    /// Total number of messages sent to clients (u64)
    OBXSyncServerStats_forwardedMessagesSent = 27,

    /// Total number of global-to-local cache hits (u64)
    OBXSyncServerStats_cacheGlobalToLocalHits = 28,

    /// Total number of global-to-local cache misses (u64)
    OBXSyncServerStats_cacheGlobalToLocalMisses = 29,

    /// Internal dev stat for ID Map caching  (u64)
    OBXSyncServerStats_cacheGlobalToLocalSize = 30,

    /// Internal dev stat for ID Map caching  (u64)
    OBXSyncServerStats_cachePeerToLocalHits = 31,

    /// Internal dev stat for ID Map caching  (u64)
    OBXSyncServerStats_cachePeerToLocalMisses = 32,

    /// Internal dev stat for ID Map caching  (u64)
    OBXSyncServerStats_cacheLocalToPeerHits = 33,

    /// Internal dev stat for ID Map caching  (u64)
    OBXSyncServerStats_cacheLocalToPeerMisses = 34,

    /// Internal dev stat for ID Map caching  (u64)
    OBXSyncServerStats_cachePeerSize = 35,

    /// Current cluster peer state (0 = unknown, 1 = leader, 2 = follower, 3 = candidate) (u64)
    OBXSyncServerStats_clusterPeerState = 36,

    /// Number of transactions between the current Tx and the oldest Tx currently ACKed on any client (current)
    /// (f64)
    OBXSyncServerStats_clientTxsBehind = 37,

    /// Number of transactions between the current Tx and the oldest Tx currently ACKed on any client (minimum)
    /// (u64)
    OBXSyncServerStats_clientTxsBehind_min = 38,

    /// Number of transactions between the current Tx and the oldest Tx currently ACKed on any client (maximum)
    /// (u64)
    OBXSyncServerStats_clientTxsBehind_max = 39,

    /// Number of connected clients (current) (f64)
    OBXSyncServerStats_connectedClients = 40,

    /// Number of connected clients (minimum) (u64)
    OBXSyncServerStats_connectedClients_min = 41,

    /// Number of connected clients (maximum) (u64)
    OBXSyncServerStats_connectedClients_max = 42,

    /// Length of the queue for regular Tasks (current) (f64)
    OBXSyncServerStats_queueLength = 43,

    /// Length of the queue for regular Tasks (minimum) (u64)
    OBXSyncServerStats_queueLength_min = 44,

    /// Length of the queue for regular Tasks (maximum) (u64)
    OBXSyncServerStats_queueLength_max = 45,

    /// Length of the async queue (current) (f64)
    OBXSyncServerStats_queueLengthAsync = 46,

    /// Length of the async queue (minimum) (u64)
    OBXSyncServerStats_queueLengthAsync_min = 47,

    /// Length of the async queue (maximum) (u64)
    OBXSyncServerStats_queueLengthAsync_max = 48,

    /// Sequence number of TX log history (current) (f64)
    OBXSyncServerStats_txHistorySequence = 49,

    /// Sequence number of TX log history (minimum) (u64)
    OBXSyncServerStats_txHistorySequence_min = 50,

    /// Sequence number of TX log history (maximum) (u64)
    OBXSyncServerStats_txHistorySequence_max = 51,

} OBXSyncServerStats;

/// Get u64 value for sync server statistics.
/// @param counter_type the counter value to be read (make sure to choose a uint64_t (u64) metric value type).
/// @param out_value receives the counter value.
/// @return OBX_SUCCESS if the counter has been successfully retrieved.
/// @return OBX_ERROR_ILLEGAL_ARGUMENT if counter_type is undefined (this also happens if the wrong type is requested)
/// @return OBX_ERROR_ILLEGAL_STATE if the server is not started.
OBX_C_API obx_err obx_sync_server_stats_u64(OBX_sync_server* server, OBXSyncServerStats counter_type,
                                            uint64_t* out_value);

/// Get double value for sync server statistics.
/// @param counter_type the counter value to be read (make sure to use a double (f64) metric value type).
/// @param out_value receives the counter value.
/// @return OBX_SUCCESS if the counter has been successfully retrieved.
/// @return OBX_ERROR_ILLEGAL_ARGUMENT if counter_type is undefined (this also happens if the wrong type is requested)
/// @return OBX_ERROR_ILLEGAL_STATE if the server is not started.
OBX_C_API obx_err obx_sync_server_stats_f64(OBX_sync_server* server, OBXSyncServerStats counter_type,
                                            double* out_value);

/// Get server runtime statistics.
/// The returned char* is valid until another call to obx_sync_server_stats_string() or the server is closed.
OBX_C_API const char* obx_sync_server_stats_string(OBX_sync_server* server, bool include_zero_values);

/// Broadcast the given 'objects message' from the server to all currently connected (and logged-in) clients.
/// @param message the prepared outgoing message; it will be freed along with any associated resources during this call
///        (regardless of the call's success/failure outcome).
/// @returns OBX_SUCCESS if the message was scheduled to be sent (no guarantees for actual sending/transmission given).
/// @returns OBX_NO_SUCCESS if the message was not sent (no error will be set).
/// @returns error code if an unexpected error occurred.
OBX_C_API obx_err obx_sync_server_send_msg_objects(OBX_sync_server* server, OBX_sync_msg_objects_builder* message);

/// Configure admin with a sync server, attaching the store and enabling custom sync-server functionality in the UI.
/// This is a replacement for obx_admin_opt_store() and obx_admin_opt_store_path() - don't set them for the server.
/// After configuring, this acts as obx_admin() - see for more details.
/// You must use obx_admin_close() to stop & free resources after you're done; obx_sync_server_stop() doesn't do that.
/// @param options configuration set up with obx_admin_opt_*. You can pass NULL to use the default options.
OBX_C_API OBX_admin* obx_sync_server_admin(OBX_sync_server* server, OBX_admin_options* options);

//---------------------------------------------------------------------------
// Custom messaging server
//---------------------------------------------------------------------------

/// Callback to create a custom messaging server.
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// @param server_id the ID that was assigned to the custom server instance
/// @param config_user_data user provided data set at registration of the server
/// @returns server user data, which will be passed on to the subsequent callbacks (OBX_custom_msg_server_func_*)
/// @returns null to indicate an error that the server could not be created
typedef void* OBX_custom_msg_server_func_create(uint64_t server_id, const char* url, const char* cert_path,
                                                void* config_user_data);

/// Callback to start a custom server.
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// @param server_user_data User supplied data returned by the function that created the server
/// @param out_port When starting, the custom server can optionally supply a port by writing to the given pointer.
///        The port value is arbitrary and, for now, is only used for debug logs.
/// @returns OBX_SUCCESS if the server was successfully started
/// @returns Any other fitting error code (OBX_ERROR_*) if the server could be started
typedef obx_err OBX_custom_msg_server_func_start(void* server_user_data, uint64_t* out_port);

/// Callback to stop and close the custom server (e.g. further messages delivery will be rejected).
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// This includes the store associated with the server; it gets closed and must not be used anymore after this call.
/// @param server_user_data User supplied data returned by the function that created the server
typedef void OBX_custom_msg_server_func_stop(void* server_user_data);

/// Callback to shut the custom server down, freeing its resources (the custom server is not used after this point).
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// @param server_user_data User supplied data returned by the function that created the server
typedef void OBX_custom_msg_server_func_shutdown(void* server_user_data);

/// Callback to enqueue a message for sending.
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// @param bytes lazy bytes storing the message
/// @param server_user_data User supplied data returned by the function that created the server
typedef bool OBX_custom_msg_server_func_client_connection_send_async(OBX_bytes_lazy* bytes, void* server_user_data,
                                                                     void* connection_user_data);

/// Callback to close the sync client connection to the custom server.
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// @param server_user_data User supplied data returned by the function that created the server
typedef void OBX_custom_msg_server_func_client_connection_close(void* server_user_data, void* connection_user_data);

/// Callback to shutdown and free all resources associated with the sync client connection to the custom server.
/// Note that the custom server may already have been shutdown at this point (e.g. no server user data is supplied).
/// Must be provided to implement a custom server. See notes on OBX_custom_msg_server_functions for more details.
/// @param connection_user_data User supplied data returned by the function that created the server
typedef void OBX_custom_msg_server_func_client_connection_shutdown(void* connection_user_data);

/// Struct of the custom server function callbacks. In order to implement the custom server, you must provide
/// custom methods for each of the members of this struct. This is then passed to obx_custom_msg_server_register()
/// to register the custom server.
typedef struct OBX_custom_msg_server_functions {
    /// Must be initialized with sizeof(OBX_custom_msg_server_functions) to "version" the struct.
    /// This allows the library (whi) to detect older or newer versions and react properly.
    size_t version;

    OBX_custom_msg_server_func_create* func_create;
    OBX_custom_msg_server_func_start* func_start;
    OBX_custom_msg_server_func_stop* func_stop;
    OBX_custom_msg_server_func_shutdown* func_shutdown;

    OBX_custom_msg_server_func_client_connection_send_async* func_conn_send_async;
    OBX_custom_msg_server_func_client_connection_close* func_conn_close;
    OBX_custom_msg_server_func_client_connection_shutdown* func_conn_shutdown;
} OBX_custom_msg_server_functions;

/// Must be called to register a protocol for a custom messaging server. Call before starting a server.
/// @param protocol the communication protocol to use, e.g. "tcp"
/// @param functions the custom server function callbacks
/// @param config_user_data user provided data set at registration of custom server
/// @returns OBX_SUCCESS if the operation was successful
/// @returns Any other fitting error code (OBX_ERROR_*) if the protocol could not be registered
OBX_C_API obx_err obx_custom_msg_server_register(const char* protocol, OBX_custom_msg_server_functions* functions,
                                                 void* config_user_data);

/// Must be called from the custom server when a new client connection becomes available.
/// @param server_id the ID that was assigned to the custom server instance
/// @param user_data user provided data set at registration of custom server
/// @returns a client connection ID that must be passed on to obx_custom_msg_server_receive_message_from_client().
/// @returns 0 in case the operation encountered an exceptional issue
OBX_C_API uint64_t obx_custom_msg_server_add_client_connection(uint64_t server_id, void* user_data);

/// Must be called from the custom server when a client connection becomes inactive (e.g. closed) and can be removed.
/// @param server_id the ID that was assigned to the custom server instance
/// @param client_connection_id the ID that was assigned to the custom client connection
/// @returns OBX_SUCCESS if the operation was successful
/// @returns OBX_NO_SUCCESS if no active server or active connection was found matching the given IDs
/// @returns OBX_ERROR_* in case the operation encountered an exceptional issue
OBX_C_API obx_err obx_custom_msg_server_remove_client_connection(uint64_t server_id, uint64_t client_connection_id);

/// Must be called from the custom server when a message is received from a client connection.
/// @param server_id the ID that was assigned to the custom server instance
/// @param client_connection_id the ID that was assigned to the custom client connection
/// @param message_data the message data in bytes
/// @returns OBX_SUCCESS if the operation was successful
/// @returns OBX_NO_SUCCESS if no active server or active connection was found matching the given IDs
/// @returns OBX_ERROR_* in case the operation encountered an exceptional issue
OBX_C_API obx_err obx_custom_msg_server_receive_message_from_client(uint64_t server_id, uint64_t client_connection_id,
                                                                    const uint8_t* message_data, size_t message_size);

//---------------------------------------------------------------------------
//  Custom messaging client
//---------------------------------------------------------------------------

/// Callback to create a custom messaging client.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_id the ID that was assigned to the client instance
/// @param config_user_data user provided data set at registration of the client
/// @returns client user data, which will be passed on to the subsequent callbacks (OBX_custom_msg_client_func_*)
/// @returns null to indicate an error that the client could not be created
typedef void* OBX_custom_msg_client_func_create(uint64_t client_id, const char* url, const char* cert_path,
                                                void* config_user_data);

/// Callback to start the client.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
/// @returns OBX_SUCCESS if the client was successfully started
/// @returns Any other fitting error code (OBX_ERROR_*) if the client could be started
typedef obx_err OBX_custom_msg_client_func_start(void* client_user_data);

/// Callback to stop and close the client (e.g. further messages delivery will be rejected).
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
typedef void OBX_custom_msg_client_func_stop(void* client_user_data);

/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
typedef void OBX_custom_msg_client_func_join(void* client_user_data);

/// Callback that tells the client it shall start trying to connect.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
typedef bool OBX_custom_msg_client_func_connect(void* client_user_data);

/// Callback that tells the client it shall disconnect.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
typedef void OBX_custom_msg_client_func_disconnect(bool clear_outgoing_messages, void* client_user_data);

/// Callback to shut the custom client down, freeing its resources.
/// The custom client is not used after this point.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
typedef void OBX_custom_msg_client_func_shutdown(void* client_user_data);

/// Callback to enqueue a message for sending.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param bytes lazy bytes storing the message
/// @param client_user_data user supplied data returned by the function that created the client
typedef bool OBX_custom_msg_client_func_send_async(OBX_bytes_lazy* bytes, void* client_user_data);

/// Callback to clear all outgoing messages.
/// Must be provided to implement a custom client. See notes on OBX_custom_msg_client_functions for more details.
/// @param client_user_data user supplied data returned by the function that created the client
typedef void OBX_custom_msg_client_func_clear_outgoing_messages(void* client_user_data);

/// Struct of the custom client function callbacks. In order to implement the custom client, you must provide
/// custom methods for each of the members of this struct. This is then passed to obx_custom_msg_client_register()
/// to register the custom client.
typedef struct OBX_custom_msg_client_functions {
    /// Must be initialized with sizeof(OBX_custom_msg_client_functions) to "version" the struct.
    /// This allows the library to detect older or newer versions and react properly.
    size_t version;

    OBX_custom_msg_client_func_create* func_create;
    OBX_custom_msg_client_func_start* func_start;
    OBX_custom_msg_client_func_connect* func_connect;
    OBX_custom_msg_client_func_disconnect* func_disconnect;
    OBX_custom_msg_client_func_stop* func_stop;
    OBX_custom_msg_client_func_join* func_join;
    OBX_custom_msg_client_func_shutdown* func_shutdown;
    OBX_custom_msg_client_func_send_async* func_send_async;
    OBX_custom_msg_client_func_clear_outgoing_messages* func_clear_outgoing_messages;
} OBX_custom_msg_client_functions;

/// States of custom msg client that must be forwarded to obx_custom_msg_client_set_state().
typedef enum {
    OBXCustomMsgClientState_Connecting = 1,
    OBXCustomMsgClientState_Connected = 2,
    OBXCustomMsgClientState_Disconnected = 3,
} OBXCustomMsgClientState;

/// Must be called to register a protocol for your custom messaging client. Call before starting a client.
/// @param protocol the communication protocol to use, e.g. "tcp"
/// @returns OBX_SUCCESS if the operation was successful
/// @returns Any other fitting error code (OBX_ERROR_*) if the protocol could not be registered
OBX_C_API obx_err obx_custom_msg_client_register(const char* protocol, OBX_custom_msg_client_functions* functions,
                                                 void* config_user_data);

/// The custom msg client must call this whenever a message is received from the server.
/// @param client_id the ID that was assigned to the client instance
/// @param message_data the message data in bytes
/// @returns OBX_SUCCESS if the given message could be forwarded
/// @returns OBX_NO_SUCCESS if no active client or active connection was found matching the given ID
/// @returns OBX_ERROR_* in case the operation encountered an exceptional issue
OBX_C_API obx_err obx_custom_msg_client_receive_message_from_server(uint64_t client_id, const uint8_t* message_data,
                                                                    size_t message_size);

/// The custom msg client must call this whenever the state (according to given enum values) changes.
/// @param client_id the ID that was assigned to the client instance
/// @param state the state to transition the custom client to
/// @returns OBX_SUCCESS if the client was in a state that allowed the transition to the given state.
/// @returns OBX_NO_SUCCESS if no active client or active connection was found matching the given ID.
/// @returns OBX_NO_SUCCESS if no state transition was possible from the current to the given state (e.g. an internal
///          "closed" state was reached).
/// @returns OBX_ERROR_* in case the operation encountered an exceptional issue
OBX_C_API obx_err obx_custom_msg_client_set_state(uint64_t client_id, OBXCustomMsgClientState state);

/// The custom msg client may call this if it has knowledge when a reconnection attempt makes sense,
/// for example, when the network becomes available.
/// @param client_id the ID that was assigned to the client instance
/// @returns OBX_SUCCESS if a reconnect was actually triggered.
/// @returns OBX_NO_SUCCESS if no reconnect was triggered.
/// @returns OBX_ERROR_* in case the operation encountered an exceptional issue
OBX_C_API obx_err obx_custom_msg_client_trigger_reconnect(uint64_t client_id);

//---------------------------------------------------------------------------
//  Misc (e.g. Sync clock)
//---------------------------------------------------------------------------

/// Gets the "raw" timestamp (milliseconds since epoch) from the given sync clock value.
/// Note that sync clock values are assigned by ObjectBox and are not to be interpreted on their own.
OBX_C_API int64_t obx_sync_clock_timestamp(uint64_t sync_clock_value);

/// Gets the corrected timestamp (milliseconds since epoch) from the given sync clock value.
/// Like obx_sync_clock_timestamp(), but applies any time correction if present in the sync clock value.
/// However, for most cases, it will return the same value as obx_sync_clock_timestamp().
OBX_C_API int64_t obx_sync_clock_timestamp_corrected(uint64_t sync_clock_value);

// NOLINTEND(modernize-use-using)

#ifdef __cplusplus
}
#endif

#endif  // OBJECTBOX_SYNC_H

/**@}*/  // end of doxygen group
