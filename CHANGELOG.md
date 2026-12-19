## [Unreleased]

## [0.3.0] - 2026-12-19

Databasus 3.80 replaced the JWT that `POST /sessions` returned with a
server-side session in the HttpOnly `databasus_session` cookie and dropped the
`Authorization: Bearer` header, so 0.2.x fails every sign-in against it with
"Databasus did not return a token". This release talks to both.

### Added

- `Client#session` (and `session:` on `Client.new`): the `databasus_session`
  cookie, sent as `Cookie` on every request. A response that renews the cookie
  updates it and one that deletes it clears it.
- `Auth#signout` (`POST /sign-outs`), which ends the client's session.
- `SignInAuthenticatorRequiredError`, raised by `Auth#signin` on the
  `AUTHENTICATOR_CODE_REQUIRED` and `AUTHENTICATOR_SETUP_REQUIRED` outcomes.
- `DatabasusRuby::SessionCookie`, which reads the cookie from a response.

### Changed

- `Auth#signin`, `#verify_sign_in_code` and `#signup` install the session
  cookie when the response sets one, and fall back to the body's `token`
  (`api_key`) for servers before 3.80. Installing one credential clears the
  other.
- A response with neither raises `DatabasusRuby::Error` "Databasus answered the
  sign-in without a session cookie or a token".

## [0.2.1] - 2026-12-15

### Added

- `BackupConfigs` endpoint (`client.backup_configs`): `list` by workspace or
  storage, `get` and `update` of a database's backup config. `update` takes a
  config read with `get` plus the fields to change, drops the read-only
  `databaseId` / `cleanup`, and sends a `nil` `storageId` as null.
- `Database#backup_config` and `Databases#backup_config(id)`.

## [0.2.0] - 2026-11-13

Targets the REST API of Databasus 3.65 and later. Databasus 3.65 replaced its
API (new paths, cursor pagination, RFC 9457 problem responses), so this release
does not talk to 3.64 or earlier: pin `~> 0.1.0` for those.

### Added

- `Restores` endpoint (`start`, `get`, `list`, `cancel`) and
  `Restores.postgresql_target`, which restores without ownership and
  privileges by default.
- `Backups#download_to(id, io)` and `Client#stream`: backups stream to an IO
  instead of being read into memory.
- `Backups#get`; `Databases#list_all`, which follows the cursor; `Databases#test`
  / `#connected?`; `Storages#backup_usage`; `Auth#verify_sign_in_code`.
- `APIError#code` (the problem's `code`); validation field errors are appended
  to the message.
- `SignInCodeRequiredError`, raised by `Auth#signin` when the account needs an
  emailed sign-in code.
- `Collection#next_cursor`, `#last_page?` and `#extras` (page-level fields such
  as the backups page's `totalUsageMb`).

### Changed

- Every path follows the 3.65 API: `POST /sessions`, `/logical-backups`,
  `POST /download-tokens`, `PUT /databases/{id}`, `/workspace-members`,
  `/audit-events`, `/instance-settings`, `/password-resets`.
- List methods take `limit:` / `after:` instead of `limit:` / `offset:`.
- Array query parameters repeat the key (`status=A&status=B`).
- `Notifiers` and `Storages` split `save` into `create` and `update(id, ...)`.
- Renamed: `Auth#send_reset_password_code` → `#request_password_reset`,
  `Databases#test_connection` → `#test`, `Workspaces#audit_logs` → `#audit_events` (filter with `author_user_id:`).
- Methods now take the target id positionally: `Databases#update(id, ...)`,
  `Users#update(id, name:, email:)`, `Users#change_password(id, new_password:)`,
  `Workspaces#update(id, name:)`.
- Workspace membership is addressed by member id: `remove_member(member_id)`,
  `change_member_role(member_id, role:)`, and
  `transfer_ownership(id, new_owner_member_id:)` replaces `new_owner_email:`.
- `Backups#list` filters with `created_before:` (was `before_date:`);
  `Databases#list` accepts `notifier_id:`.
- `APIError` messages come from the problem's `detail` / `title`;
  `APIError.from_response` accepts a `body:` override for streamed responses.
- JSON responses are parsed for any `*json*` content type
  (e.g. `application/problem+json`).

### Removed

- Offset pagination (`Collection#total`, `#limit`, `#offset`, `#next_offset`).
- Endpoints the API dropped: OAuth callbacks (`Auth#github_callback`,
  `#google_callback`), `Users#me`, `#update_me`, `#invite`, readonly and
  replication users (`Databases#create_readonly_user`,
  `#create_replication_only_user`, `#readonly`, `#readonly?`), `Databases#test_connection_direct`,
  notifier usage counts (`Databases#notifier_databases_count`,
  `#notifier_using?`), and the `direct_test` methods of `Notifiers` and
  `Storages`.

## [0.1.0]

### Added

- `DatabasusRuby::Client` with bearer authentication, an optional default
  `workspace_id`, an optional `agent_id`, and one memoized endpoint object per
  API domain.
- Endpoint coverage for `auth`, `users` (profile, administration, instance
  settings), `workspaces` (settings, membership, audit logs), `databases`,
  logical `backups`, `storages` and `notifiers`.
- `DatabasusRuby::Collection`, a uniform `Enumerable` return value for every
  list endpoint, normalizing the API's bare-array, paginated-envelope and
  unpaginated-envelope shapes and exposing `total` / `limit` / `offset` /
  `next_offset`.
- `DatabasusRuby::Object` payload wrapper: nested hashes and arrays are wrapped
  on access, snake_case reads camelCase keys, and omitted fields read as `nil`.
- Error hierarchy under `DatabasusRuby::Error`: `APIError` and its per-status
  subclasses carry the status and decoded body; `ConfigurationError` is raised
  before a request when the client is missing a required value.
- `Databases#backups` and `Databases#backup`, listing and queueing the backups
  of one database by delegating to the `backups` endpoint.
- RBS signatures for the full public API.

## [0.0.1] - 2026-08-04

- Initial release
