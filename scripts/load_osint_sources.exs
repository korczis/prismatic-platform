#!/usr/bin/env mix run

# Force OSINT Sources Reload Script
# Loads 27,333 OSINT sources into Meilisearch

IO.puts("\n🏹 ARCHER SUPREME - Force OSINT Sources Reload")
IO.puts("=" <> String.duplicate("=", 70))

# Trigger reload
IO.puts("Triggering OSINT sources reload...")
Prismatic.OSINT.SourcesInitializer.reload()

# Wait for completion
IO.puts("Waiting for load to complete (this may take 1-2 minutes)...")
Process.sleep(5000)

# Check status every 5 seconds
Enum.reduce_while(1..24, nil, fn iteration, _acc ->
  Process.sleep(5000)

  status = Prismatic.OSINT.SourcesInitializer.status()
  IO.puts("\nIteration #{iteration}: #{inspect(status.state)}")

  case status.state do
    :loaded ->
      IO.puts("\n✅ OSINT sources successfully loaded!")
      IO.puts("Total sources: #{status.total_sources}")
      IO.puts("Indexed: #{status.indexed}")
      IO.puts("Failed: #{status.failed}")
      IO.puts("Duration: #{status.duration_ms}ms")
      {:halt, :success}

    :error ->
      IO.puts("\n❌ OSINT loading failed!")
      IO.puts("Error: #{inspect(status)}")
      {:halt, :error}

    :loading ->
      IO.write(".")
      {:cont, nil}

    _ ->
      IO.puts("Status: #{inspect(status)}")
      {:cont, nil}
  end
end)

IO.puts("\n" <> String.duplicate("=", 70))
