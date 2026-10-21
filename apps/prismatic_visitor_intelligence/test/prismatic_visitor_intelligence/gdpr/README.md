# Gdpr

Test folder mirroring the lib hierarchy. Documents the test categories grouped here.

_Path: `apps/prismatic_visitor_intelligence/test/prismatic_visitor_intelligence/gdpr`_

## Navigation

- **Parent**: [prismatic_visitor_intelligence/](../README.md)
- **Children**:
  - [property_tests/](./property_tests/README.md)

## Test Categories

- Unit: `data_export_service_test.exs`, `data_deletion_service_test.exs`,
  `gdpr_api_test.exs`, `token_forgery_test.exs`, `token_secret_test.exs`.
- Database: `gdpr_database_test.exs` inserts rows into the real visitor tables inside an
  `Ecto.Adapters.SQL.Sandbox` transaction. It covers subject-to-session resolution
  (never by a fingerprint recomputed from ip and user agent),
  export by `session_id` with date ranges and 10k rows, erasure that proves the rows
  are gone along with the session-keyed cache entries (including sessions the pipeline
  cached but never stored), CSV formula neutralisation, and typed errors on database
  failure. The under-5s export check is tagged
  `:performance`.
- Property: `property_tests/`.

Every test that calls `export_all` or `execute_erasure` checks out a sandbox connection,
because both functions now read or delete rows in Postgres. Tests that erase also call
`start_supervised!(SuppressionList)`, because the application does not supervise it.

---

[Up to prismatic_visitor_intelligence](../../../README.md)
