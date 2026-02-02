#!/usr/bin/env elixir
# Test script to verify API discovery functionality
# Run with: mix run scripts/test-api-discovery.exs

IO.puts("=============================================================================")
IO.puts("Testing Prismatic API Discovery")
IO.puts("=============================================================================\n")

# Ensure all apps are started
Application.ensure_all_started(:prismatic_api)

# Wait for registry to initialize
Process.sleep(2000)

# Test discovery
IO.puts("📍 Testing endpoint discovery...")

case PrismaticApi.Discovery.Registry.health() do
  :ok ->
    IO.puts("✅ Registry is operational")

    endpoints = PrismaticApi.Discovery.Registry.all_endpoints()
    count = length(endpoints)

    IO.puts("✅ Discovered #{count} endpoints\n")

    # Show sample endpoints
    IO.puts("📋 Sample endpoints:")

    endpoints
    |> Enum.take(10)
    |> Enum.each(fn endpoint ->
      IO.puts("  • #{endpoint.app_name}/#{endpoint.action_name} -> #{endpoint.module}.#{endpoint.function}/#{endpoint.arity}")
    end)

    # Group by app
    IO.puts("\n📊 Endpoints by application:")

    endpoints
    |> Enum.group_by(& &1.app_name)
    |> Enum.each(fn {app, app_endpoints} ->
      IO.puts("  • #{app}: #{length(app_endpoints)} endpoints")
    end)

    # Test specific lookup
    IO.puts("\n🔍 Testing specific endpoint lookup...")

    case PrismaticApi.Discovery.Registry.lookup("prismatic_perimeter", "discover") do
      {:ok, endpoint} ->
        IO.puts("✅ Found endpoint: #{inspect(endpoint.module)}.#{endpoint.function}/#{endpoint.arity}")
        IO.puts("   HTTP Method: #{endpoint.http_method}")
        IO.puts("   Documentation: #{String.slice(endpoint.doc || "No documentation", 0, 100)}...")

      {:error, :not_found} ->
        IO.puts("⚠️  Endpoint 'prismatic_perimeter/discover' not found")
    end

    # Generate summary
    IO.puts("\n=============================================================================")
    IO.puts("Summary:")
    IO.puts("  Total Endpoints: #{count}")
    IO.puts("  Applications: #{endpoints |> Enum.map(& &1.app_name) |> Enum.uniq() |> length()}")
    IO.puts("  Modules: #{endpoints |> Enum.map(& &1.module) |> Enum.uniq() |> length()}")
    IO.puts("=============================================================================")

  :error ->
    IO.puts("❌ Registry is not operational")
    exit(1)
end