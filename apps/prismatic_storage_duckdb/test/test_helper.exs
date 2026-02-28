# Test configuration for DuckDB adapter
# Ensures test isolation and prevents file lock contention

# Configure ExUnit for proper test isolation
ExUnit.start()

# Exclude tests tagged with :skip
ExUnit.configure(exclude: [:skip])

# Configure DuckDB to use unique in-memory databases per test
# This prevents file lock contention during parallel test execution
Application.put_env(:prismatic_storage_duckdb, :test_mode, true)
Application.put_env(:prismatic_storage_duckdb, :use_memory_db, true)
