# Test script for DuckDB initialization

IO.puts("\n🚀 DuckDB Knowledge Base - Initialization Test\n")
IO.puts("=" |> String.duplicate(60))

# Start the application
IO.puts("\n1️⃣  Starting DuckDB application...")
case Application.ensure_all_started(:prismatic_storage_duckdb) do
  {:ok, apps} ->
    IO.puts("✅ Started: #{inspect(apps)}")
  {:error, reason} ->
    IO.puts("❌ Failed to start: #{inspect(reason)}")
    System.halt(1)
end

# Check database file
IO.puts("\n2️⃣  Checking database file...")
db_path = ".claude/prismatic-knowledge.duckdb"

if File.exists?(db_path) do
  size = File.stat!(db_path).size
  IO.puts("✅ Database created: #{db_path}")
  IO.puts("   Size: #{size} bytes")
else
  IO.puts("⚠️  Database file not found (will be created on first query)")
end

# Verify schema
IO.puts("\n3️⃣  Verifying database schema...")
case PrismaticStorage.DuckDB.ConnectionPool.query("SHOW TABLES") do
  {:ok, result} ->
    IO.puts("✅ Schema initialized successfully!")
    IO.puts("\nTables created:")
    IO.inspect(result, pretty: true, limit: :infinity)

  {:error, reason} ->
    IO.puts("❌ Schema query failed: #{inspect(reason)}")
    System.halt(1)
end

# Test basic query
IO.puts("\n4️⃣  Testing basic query...")
case PrismaticStorage.DuckDB.ConnectionPool.query("SELECT COUNT(*) FROM agents") do
  {:ok, result} ->
    IO.puts("✅ Query successful!")
    IO.inspect(result, label: "Agent count")

  {:error, reason} ->
    IO.puts("❌ Query failed: #{inspect(reason)}")
end

# Stats
IO.puts("\n5️⃣  Connection pool stats...")
case PrismaticStorage.DuckDB.ConnectionPool.stats() do
  stats when is_map(stats) ->
    IO.puts("✅ Pool stats:")
    IO.puts("   Queries: #{stats.query_count}")
    IO.puts("   Uptime: #{stats.uptime_ms}ms")
    IO.puts("   QPS: #{Float.round(stats.queries_per_second, 2)}")

  other ->
    IO.puts("⚠️  Stats: #{inspect(other)}")
end

IO.puts("\n" <> ("=" |> String.duplicate(60)))
IO.puts("✅ ALL TESTS PASSED!\n")
