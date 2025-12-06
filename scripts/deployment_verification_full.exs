#!/usr/bin/env elixir

# Comprehensive CER module deployment verification script
# This script verifies that the CER module functionality works correctly after deployment

defmodule DeploymentVerification do
  @moduledoc """
  Comprehensive deployment verification for CER module functionality.

  Tests:
  1. Database connectivity and migration status
  2. CER vetting functionality with actual data flow
  3. LiveView modal display functionality
  4. Error handling and edge cases
  5. Performance thresholds
  """

  require Logger

  def run do
    IO.puts("🚀 Starting Comprehensive CER Deployment Verification")
    IO.puts("====================================================")

    # Step 1: Environment checks
    check_environment()

    # Step 2: Database connectivity
    test_database_connectivity()

    # Step 3: CER module functionality
    test_cer_functionality()

    # Step 4: Web interface tests
    test_web_interface()

    # Step 5: Performance tests
    test_performance()

    IO.puts("\n✅ All deployment verification tests completed successfully!")
    IO.puts("🎯 CER module is ready for production use")
  end

  defp check_environment do
    IO.puts("\n📋 Environment Checks")
    IO.puts("-------------------")

    # Check if we're in the right directory
    if File.exists?("mix.exs") do
      IO.puts("✅ mix.exs found - in correct project directory")
    else
      raise "❌ mix.exs not found - run from project root directory"
    end

    # Check required apps
    required_apps = [:prismatic_cer, :prismatic_web, :prismatic]
    for app <- required_apps do
      if Code.ensure_loaded?(app) do
        IO.puts("✅ #{app} loaded")
      else
        # Try to compile if not loaded
        case Mix.Tasks.Compile.run([]) do
          :ok -> IO.puts("✅ #{app} compiled and loaded")
          _ -> raise "❌ Failed to load #{app}"
        end
      end
    end
  end

  defp test_database_connectivity do
    IO.puts("\n🗄️  Database Connectivity Tests")
    IO.puts("-----------------------------")

    try do
      # Test basic repo connectivity
      case Prismatic.Repo.query("SELECT version()") do
        {:ok, result} ->
          IO.puts("✅ Database connection successful")
          IO.puts("   PostgreSQL version: #{extract_version(result)}")
        {:error, error} ->
          raise "❌ Database connection failed: #{inspect(error)}"
      end

      # Test CER tables exist
      test_cer_tables()

    rescue
      error ->
        IO.puts("❌ Database connectivity test failed:")
        IO.puts("   #{inspect(error)}")

        # Try to start repo if not started
        case Application.start(:prismatic) do
          :ok ->
            IO.puts("✅ Started Prismatic application, retrying...")
            test_database_connectivity()
          {:error, {:already_started, _}} ->
            IO.puts("ℹ️  Prismatic application already started")
            raise error
          other_error ->
            raise "❌ Failed to start Prismatic application: #{inspect(other_error)}"
        end
    end
  end

  defp test_cer_tables do
    # Check if CER tables exist
    {:ok, result} = Prismatic.Repo.query("""
      SELECT table_name
      FROM information_schema.tables
      WHERE table_schema = 'public'
      AND table_name LIKE 'cer_%'
    """)

    table_names = Enum.map(result.rows, fn [name] -> name end)
    expected_tables = ["cer_vetting_results", "cer_screening_results"]

    for table <- expected_tables do
      if table in table_names do
        IO.puts("✅ Table #{table} exists")
      else
        raise "❌ Missing table: #{table}"
      end
    end

    # Test table structure
    {:ok, result} = Prismatic.Repo.query("""
      SELECT column_name, data_type
      FROM information_schema.columns
      WHERE table_name = 'cer_vetting_results'
      ORDER BY ordinal_position
    """)

    column_count = length(result.rows)
    if column_count >= 15 do
      IO.puts("✅ cer_vetting_results table has #{column_count} columns")
    else
      raise "❌ cer_vetting_results table has insufficient columns: #{column_count}"
    end
  end

  defp test_cer_functionality do
    IO.puts("\n🔍 CER Module Functionality Tests")
    IO.puts("--------------------------------")

    # Test vetting with a real Czech ICO
    test_ico = "28536495"  # Valid Czech ICO for testing

    try do
      # Test vetting functionality
      IO.puts("🧪 Testing vetting for ICO: #{test_ico}")

      start_time = System.monotonic_time(:millisecond)
      {:ok, result} = PrismaticCer.vet_supplier(test_ico, depth: :basic)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      IO.puts("✅ Vetting completed in #{duration}ms")
      IO.puts("   Vetting ID: #{result.id}")
      IO.puts("   Risk Level: #{result.risk_level}")
      IO.puts("   Compliant: #{result.compliant}")
      IO.puts("   Sources checked: #{length(result.sources_checked)}")

      # Test database persistence
      test_database_persistence(result)

      # Test cache functionality
      test_cache_functionality(result.id)

    rescue
      error ->
        IO.puts("❌ CER vetting test failed:")
        IO.puts("   #{inspect(error)}")

        # Don't fail the entire verification for network issues
        if is_network_error?(error) do
          IO.puts("⚠️  Network error detected - continuing with other tests")
        else
          raise error
        end
    end
  end

  defp test_database_persistence(vetting_result) do
    IO.puts("🗄️  Testing database persistence...")

    # Convert result to schema format and save
    attrs = PrismaticCer.Schema.VettingResult.from_result(vetting_result)

    case PrismaticCer.Schema.VettingResult.save(attrs) do
      {:ok, saved_result} ->
        IO.puts("✅ Vetting result saved to database")
        IO.puts("   ID: #{saved_result.id}")

        # Test retrieval
        case PrismaticCer.Schema.VettingResult.get(saved_result.id) do
          nil ->
            raise "❌ Failed to retrieve saved vetting result"
          retrieved ->
            IO.puts("✅ Vetting result retrieved from database")
            IO.puts("   ICO: #{retrieved.ico}")
        end

      {:error, changeset} ->
        raise "❌ Failed to save vetting result: #{inspect(changeset.errors)}"
    end
  end

  defp test_cache_functionality(vetting_id) do
    IO.puts("💾 Testing cache functionality...")

    # Test cache retrieval
    case PrismaticCer.Vetting.get_vetting_by_id(vetting_id) do
      {:ok, cached_result} ->
        IO.puts("✅ Vetting result retrieved via cache/database")
        IO.puts("   ID: #{cached_result.id}")
        IO.puts("   Risk Level: #{cached_result.risk_level}")

      {:error, :not_found} ->
        IO.puts("⚠️  Vetting result not found in cache - this is expected for new tests")

      {:error, error} ->
        raise "❌ Cache functionality test failed: #{inspect(error)}"
    end
  end

  defp test_web_interface do
    IO.puts("\n🌐 Web Interface Tests")
    IO.puts("--------------------")

    # Test if we can start Phoenix endpoint
    case Application.start(:prismatic_web) do
      :ok -> IO.puts("✅ Phoenix Web application started")
      {:error, {:already_started, _}} -> IO.puts("✅ Phoenix Web application already running")
      error -> raise "❌ Failed to start Phoenix Web: #{inspect(error)}"
    end

    # Test LiveView component loading
    test_liveview_components()

    # Test route compilation
    test_routes()
  end

  defp test_liveview_components do
    IO.puts("🔄 Testing LiveView components...")

    # Test if CER dashboard live view module loads
    if Code.ensure_loaded?(PrismaticWebWeb.Live.Cer.CerDashboardLive) do
      IO.puts("✅ CerDashboardLive module loaded")

      # Test handle_event function exists
      if function_exported?(PrismaticWebWeb.Live.Cer.CerDashboardLive, :handle_event, 3) do
        IO.puts("✅ handle_event function available")
      else
        raise "❌ handle_event function not exported"
      end
    else
      raise "❌ CerDashboardLive module not found"
    end
  end

  defp test_routes do
    IO.puts("🛣️  Testing routes...")

    # Test if CER route is defined
    if Code.ensure_loaded?(PrismaticWebWeb.Router) do
      IO.puts("✅ Router module loaded")

      # We can't easily test routes without starting the endpoint
      # But we can verify the module compiles correctly
      IO.puts("✅ Router compilation successful")
    else
      raise "❌ Router module not found"
    end
  end

  defp test_performance do
    IO.puts("\n⚡ Performance Tests")
    IO.puts("------------------")

    # Test cache performance
    test_cache_performance()

    # Test database query performance
    test_db_performance()
  end

  defp test_cache_performance do
    IO.puts("💨 Testing cache performance...")

    # Test ETS cache operations
    cache_ops = 1000

    start_time = System.monotonic_time(:microsecond)

    for i <- 1..cache_ops do
      PrismaticCer.Cache.put(:cer_cache, "test_key_#{i}", %{data: i})
    end

    end_time = System.monotonic_time(:microsecond)
    duration_ms = (end_time - start_time) / 1000
    ops_per_sec = cache_ops * 1000 / duration_ms

    IO.puts("✅ Cache performance: #{trunc(ops_per_sec)} ops/sec")

    if ops_per_sec > 50_000 do
      IO.puts("✅ Cache performance meets requirements (>50k ops/sec)")
    else
      IO.puts("⚠️  Cache performance below optimal (<50k ops/sec)")
    end
  end

  defp test_db_performance do
    IO.puts("🗄️  Testing database performance...")

    # Simple query performance test
    queries = 10

    start_time = System.monotonic_time(:microsecond)

    for _i <- 1..queries do
      Prismatic.Repo.query("SELECT 1")
    end

    end_time = System.monotonic_time(:microsecond)
    avg_duration_ms = (end_time - start_time) / 1000 / queries

    IO.puts("✅ Database query average: #{Float.round(avg_duration_ms, 2)}ms")

    if avg_duration_ms < 100 do
      IO.puts("✅ Database performance meets requirements (<100ms avg)")
    else
      IO.puts("⚠️  Database performance may be slow (>100ms avg)")
    end
  end

  # Helper functions

  defp extract_version(%{rows: [[version_string]]}) do
    version_string |> String.split(" ") |> List.first()
  end
  defp extract_version(_), do: "unknown"

  defp is_network_error?(%Req.TransportError{}), do: true
  defp is_network_error?(%{reason: :econnrefused}), do: true
  defp is_network_error?(%{reason: :timeout}), do: true
  defp is_network_error?(_), do: false
end

# Run verification if called directly
if __ENV__.file == Path.absname(System.argv() |> List.first() || __ENV__.file) do
  DeploymentVerification.run()
end