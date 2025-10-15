# Prismatic Storage Deployment & Configuration

## Storage Adapter Telemetry Handler

**Robust storage telemetry logging is now provided by [`PrismaticCore.Telemetry.StorageConsoleLogger`](apps/prismatic_core/lib/prismatic_core/telemetry/storage_console_logger.ex:1).**

- This handler logs all storage adapter errors, slow operations, and missing adapter issues.
- It will **never detach itself** on error, ensuring observability is always maintained.
- Errors are logged using [`PrismaticCore.Utils.Logging`](apps/prismatic_core/lib/prismatic_core/utils/logging.ex:1).

### How to Enable

Add the following to your application startup (e.g., in your `Application.start/2`):

```elixir
PrismaticCore.Telemetry.StorageConsoleLogger.attach()
```

This will attach the handler to all relevant storage adapter telemetry events.

### Required Storage Adapters

All adapters referenced in telemetry/logging must be present and registered in your configuration and database. Supported types:

- `:ets`
- `:ecto`
- `:meilisearch`
- `:kuzudb`
- `:redis`
- `:s3`

See [`PrismaticCore.Schema.Storage.Adapter`](apps/prismatic_core/lib/prismatic_core/schema/storage/adapter.ex:1) for details and configuration validation.

### Error Handling

- If a storage adapter is missing or misconfigured, a clear error is logged, but telemetry/logging will continue.
- No telemetry handler will detach itself due to adapter errors.

### Deployment Checklist

- [x] Ensure all required adapters are configured and present in the database.
- [x] Attach the robust storage telemetry handler at startup.
- [x] Review logs for any `adapter_not_found` or slow operation warnings.
- [x] Update this documentation if new adapter types are added.
