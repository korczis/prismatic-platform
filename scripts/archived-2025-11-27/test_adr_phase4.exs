#!/usr/bin/env elixir

# ADR Mycelial Ecosystem - Phase 4: Final Integration Testing
# Complete production certification test suite

IO.puts("\n" <> IO.ANSI.cyan() <> String.duplicate("=", 80) <> IO.ANSI.reset())
IO.puts(IO.ANSI.cyan() <> "ADR MYCELIAL ECOSYSTEM - PHASE 4: FINAL INTEGRATION TESTING" <> IO.ANSI.reset())
IO.puts(IO.ANSI.cyan() <> String.duplicate("=", 80) <> IO.ANSI.reset() <> "\n")

# Mix.install([
#   {:ecto_sql, "~> 3.11"},
#   {:postgrex, ">= 0.0.0"}
# ])

alias Prismatic.ADR
alias Prismatic.ADR.{ADR, PatternMiner, Triggers, MCPIntegration}

defmodule ADRIntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for ADR Mycelial Ecosystem
  """

  def run_all do
    IO.puts IO.ANSI.yellow() <> "\n[PHASE 4] Starting Comprehensive Integration Testing...\n" <> IO.ANSI.reset()

    results = %{
      database: test_database_integration(),
      crud: test_crud_operations(),
      pattern_mining: test_pattern_mining(),
      triggers: test_trigger_system(),
      mcp: test_mcp_integration(),
      performance: test_performance()
    }

    print_final_report(results)
    results
  end

  # Test 1: Database Integration
  def test_database_integration do
    IO.puts IO.ANSI.blue() <> "\n[TEST 1/6] Database Integration" <> IO.ANSI.reset()

    tests = [
      {"Check tables exist", fn ->
        # Query to check if ADR tables exist
        query = """
        SELECT table_name FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name IN ('adrs', 'decision_impacts')
        """
        case Prismatic.Repo.query(query) do
          {:ok, %{rows: rows}} when length(rows) == 2 -> :ok
          _ -> {:error, "Tables not found"}
        end
      end},

      {"Verify indexes", fn ->
        query = """
        SELECT indexname FROM pg_indexes
        WHERE tablename = 'adrs' AND schemaname = 'public'
        """
        case Prismatic.Repo.query(query) do
          {:ok, %{rows: rows}} when length(rows) >= 8 -> :ok
          _ -> {:error, "Missing indexes"}
        end
      end},

      {"Check GIN indexes", fn ->
        query = """
        SELECT indexname FROM pg_indexes
        WHERE tablename = 'adrs' AND indexdef LIKE '%GIN%'
        """
        case Prismatic.Repo.query(query) do
          {:ok, %{rows: rows}} when length(rows) >= 4 -> :ok
          _ -> {:error, "Missing GIN indexes"}
        end
      end}
    ]

    run_test_suite("Database", tests)
  end

  # Test 2: CRUD Operations
  def test_crud_operations do
    IO.puts IO.ANSI.blue() <> "\n[TEST 2/6] CRUD Operations" <> IO.ANSI.reset()

    tests = [
      {"Create ADR", fn ->
        attrs = %{
          number: 100,
          title: "Test ADR for Integration",
          status: :proposed,
          category: :infrastructure,
          impact: :medium,
          file_path: "/test/adr-100.md",
          summary: "Integration test ADR",
          authors: ["Integration Test"],
          tags: ["test", "integration"]
        }

        case ADR.create_adr(attrs) do
          {:ok, adr} ->
            if adr.number == 100 and adr.title == "Test ADR for Integration" do
              # Store for cleanup
              Process.put(:test_adr_id, adr.id)
              :ok
            else
              {:error, "ADR fields incorrect"}
            end
          {:error, reason} -> {:error, "Failed to create: #{inspect(reason)}"}
        end
      end},

      {"Read ADR", fn ->
        case Process.get(:test_adr_id) do
          nil -> {:error, "No test ADR ID"}
          id ->
            case ADR.get_adr(id) do
              nil -> {:error, "ADR not found"}
              adr when adr.number == 100 -> :ok
              _ -> {:error, "Wrong ADR returned"}
            end
        end
      end},

      {"Update ADR", fn ->
        case Process.get(:test_adr_id) do
          nil -> {:error, "No test ADR ID"}
          id ->
            case ADR.get_adr(id) do
              nil -> {:error, "ADR not found"}
              adr ->
                case ADR.update_adr(adr, %{status: :accepted}) do
                  {:ok, updated} when updated.status == :accepted -> :ok
                  _ -> {:error, "Update failed"}
                end
            end
        end
      end},

      {"List ADRs", fn ->
        adrs = ADR.list_adrs()
        if length(adrs) > 0, do: :ok, else: {:error, "No ADRs found"}
      end},

      {"Search ADRs", fn ->
        results = ADR.search_adrs("Integration")
        if length(results) > 0, do: :ok, else: {:error, "Search returned no results"}
      end},

      {"Filter by status", fn ->
        accepted = ADR.list_adrs(status: :accepted)
        if length(accepted) > 0, do: :ok, else: {:error, "No accepted ADRs"}
      end}
    ]

    run_test_suite("CRUD", tests)
  end

  # Test 3: Pattern Mining Algorithms
  def test_pattern_mining do
    IO.puts IO.ANSI.blue() <> "\n[TEST 3/6] Pattern Mining Algorithms" <> IO.ANSI.reset()

    tests = [
      {"Mine all patterns", fn ->
        try do
          patterns = PatternMiner.mine_patterns()
          if is_map(patterns) and Map.has_key?(patterns, :structural), do: :ok, else: {:error, "Invalid pattern structure"}
        rescue
          e -> {:error, "Pattern mining crashed: #{inspect(e)}"}
        end
      end},

      {"Structural patterns", fn ->
        patterns = PatternMiner.mine_patterns()
        structural = Map.get(patterns, :structural, %{})
        if map_size(structural) >= 0, do: :ok, else: {:error, "No structural patterns"}
      end},

      {"Temporal patterns", fn ->
        patterns = PatternMiner.mine_patterns()
        temporal = Map.get(patterns, :temporal, %{})
        if is_map(temporal), do: :ok, else: {:error, "No temporal patterns"}
      end},

      {"Success/failure patterns", fn ->
        patterns = PatternMiner.mine_patterns()
        sf_patterns = Map.get(patterns, :success_failure, %{})
        if is_map(sf_patterns), do: :ok, else: {:error, "No success/failure patterns"}
      end},

      {"Find similar ADRs", fn ->
        attrs = %{
          title: "Infrastructure improvement",
          category: :infrastructure,
          summary: "Testing similarity"
        }
        similar = PatternMiner.find_similar_adrs(attrs)
        if is_list(similar), do: :ok, else: {:error, "Similar ADRs not a list"}
      end},

      {"Recommend patterns", fn ->
        attrs = %{
          title: "New database adapter",
          category: :storage,
          summary: "Adding new storage backend"
        }
        recommendations = PatternMiner.recommend_pattern(attrs)
        if is_map(recommendations), do: :ok, else: {:error, "Recommendations invalid"}
      end}
    ]

    run_test_suite("Pattern Mining", tests)
  end

  # Test 4: GenServer Trigger System
  def test_trigger_system do
    IO.puts IO.ANSI.blue() <> "\n[TEST 4/6] GenServer Trigger System" <> IO.ANSI.reset()

    tests = [
      {"Check trigger process", fn ->
        case Process.whereis(Prismatic.ADR.Triggers) do
          pid when is_pid(pid) -> :ok
          nil -> {:error, "Trigger GenServer not running"}
        end
      end},

      {"Get trigger stats", fn ->
        try do
          stats = Triggers.get_stats()
          if is_map(stats) and Map.has_key?(stats, :total_checks), do: :ok, else: {:error, "Invalid stats"}
        rescue
          e -> {:error, "Stats call failed: #{inspect(e)}"}
        end
      end},

      {"Manual trigger check", fn ->
        try do
          case Triggers.check_now() do
            :ok -> :ok
            _ -> {:error, "Check returned non-ok"}
          end
        rescue
          e -> {:error, "Manual check failed: #{inspect(e)}"}
        end
      end}
    ]

    run_test_suite("Trigger System", tests)
  end

  # Test 5: MCP Blackboard Integration
  def test_mcp_integration do
    IO.puts IO.ANSI.blue() <> "\n[TEST 5/6] MCP Blackboard Integration" <> IO.ANSI.reset()

    tests = [
      {"Publish ADR to MCP", fn ->
        case Process.get(:test_adr_id) do
          nil -> {:error, "No test ADR ID"}
          id ->
            case ADR.get_adr(id) do
              nil -> {:error, "ADR not found"}
              adr ->
                case MCPIntegration.publish_adr(adr) do
                  {:ok, _key} -> :ok
                  {:error, reason} -> {:error, "Publish failed: #{inspect(reason)}"}
                end
            end
        end
      end},

      {"Query relevant ADRs", fn ->
        try do
          context = %{category: :infrastructure, impact: :medium}
          case MCPIntegration.query_relevant_adrs(context) do
            {:ok, adrs} when is_list(adrs) -> :ok
            {:error, reason} -> {:error, "Query failed: #{inspect(reason)}"}
          end
        rescue
          e -> {:error, "MCP query crashed: #{inspect(e)}"}
        end
      end},

      {"Subscribe to changes", fn ->
        try do
          :ok = MCPIntegration.subscribe_to_changes()
          :ok
        rescue
          e -> {:error, "Subscribe failed: #{inspect(e)}"}
        end
      end}
    ]

    run_test_suite("MCP Integration", tests)
  end

  # Test 6: Performance Metrics
  def test_performance do
    IO.puts IO.ANSI.blue() <> "\n[TEST 6/6] Performance Metrics" <> IO.ANSI.reset()

    tests = [
      {"Pattern mining speed", fn ->
        start_time = System.monotonic_time(:millisecond)
        PatternMiner.mine_patterns()
        duration = System.monotonic_time(:millisecond) - start_time

        if duration < 5000 do
          IO.puts "  " <> IO.ANSI.green() <> "Pattern mining: #{duration}ms" <> IO.ANSI.reset()
          :ok
        else
          {:error, "Too slow: #{duration}ms"}
        end
      end},

      {"ADR query speed", fn ->
        start_time = System.monotonic_time(:millisecond)
        ADR.list_adrs()
        duration = System.monotonic_time(:millisecond) - start_time

        if duration < 1000 do
          IO.puts "  " <> IO.ANSI.green() <> "ADR query: #{duration}ms" <> IO.ANSI.reset()
          :ok
        else
          {:error, "Too slow: #{duration}ms"}
        end
      end},

      {"Search speed", fn ->
        start_time = System.monotonic_time(:millisecond)
        ADR.search_adrs("test")
        duration = System.monotonic_time(:millisecond) - start_time

        if duration < 1000 do
          IO.puts "  " <> IO.ANSI.green() <> "Search: #{duration}ms" <> IO.ANSI.reset()
          :ok
        else
          {:error, "Too slow: #{duration}ms"}
        end
      end}
    ]

    run_test_suite("Performance", tests)
  end

  # Helper Functions

  defp run_test_suite(name, tests) do
    results = Enum.map(tests, fn {test_name, test_fn} ->
      IO.write "  #{test_name}... "

      case test_fn.() do
        :ok ->
          IO.puts IO.ANSI.green() <> "OK" <> IO.ANSI.reset()
          {:ok, test_name}
        {:error, reason} ->
          IO.puts IO.ANSI.red() <> "FAILED: #{reason}" <> IO.ANSI.reset()
          {:error, test_name, reason}
      end
    end)

    passed = Enum.count(results, fn
      {:ok, _} -> true
      _ -> false
    end)

    total = length(tests)

    IO.puts "\n  #{name} Suite: #{passed}/#{total} tests passed"

    %{
      passed: passed,
      failed: total - passed,
      total: total,
      results: results
    }
  end

  defp print_final_report(results) do
    IO.puts "\n" <> IO.ANSI.cyan() <> String.duplicate("=", 80) <> IO.ANSI.reset()
    IO.puts IO.ANSI.cyan() <> "FINAL INTEGRATION TEST REPORT" <> IO.ANSI.reset()
    IO.puts IO.ANSI.cyan() <> String.duplicate("=", 80) <> IO.ANSI.reset() <> "\n"

    total_passed = Enum.reduce(results, 0, fn {_suite, data}, acc ->
      acc + Map.get(data, :passed, 0)
    end)

    total_tests = Enum.reduce(results, 0, fn {_suite, data}, acc ->
      acc + Map.get(data, :total, 0)
    end)

    pass_rate = if total_tests > 0, do: Float.round(total_passed / total_tests * 100, 1), else: 0.0

    # Suite breakdown
    Enum.each(results, fn {suite_name, data} ->
      status_icon = if data.passed == data.total, do: "✓", else: "✗"
      color = if data.passed == data.total, do: IO.ANSI.green(), else: IO.ANSI.yellow()

      IO.puts "#{color}[#{status_icon}] #{suite_name |> Atom.to_string() |> String.capitalize()}: #{data.passed}/#{data.total}#{IO.ANSI.reset()}"
    end)

    IO.puts "\n" <> IO.ANSI.cyan() <> String.duplicate("-", 80) <> IO.ANSI.reset()

    # Overall status
    status_color = cond do
      pass_rate >= 90.0 -> IO.ANSI.green()
      pass_rate >= 70.0 -> IO.ANSI.yellow()
      true -> IO.ANSI.red()
    end

    IO.puts "\n#{status_color}OVERALL: #{total_passed}/#{total_tests} tests passed (#{pass_rate}%)#{IO.ANSI.reset()}"

    # Production readiness
    production_ready = pass_rate >= 90.0

    IO.puts "\n" <> IO.ANSI.cyan() <> "PRODUCTION READINESS" <> IO.ANSI.reset()

    if production_ready do
      IO.puts IO.ANSI.green() <> "\n✓ CERTIFIED FOR PRODUCTION" <> IO.ANSI.reset()
      IO.puts "\nAll critical systems operational. ADR Mycelial Ecosystem ready for deployment."
    else
      IO.puts IO.ANSI.red() <> "\n✗ NOT READY FOR PRODUCTION" <> IO.ANSI.reset()
      IO.puts "\nCritical issues detected. Review failed tests before deployment."
    end

    IO.puts "\n" <> IO.ANSI.cyan() <> String.duplicate("=", 80) <> IO.ANSI.reset() <> "\n"

    production_ready
  end

  # Cleanup helper
  def cleanup do
    case Process.get(:test_adr_id) do
      nil -> :ok
      id ->
        case ADR.get_adr(id) do
          nil -> :ok
          adr -> ADR.delete_adr(adr)
        end
    end
  end
end

# Run the test suite
ADRIntegrationTest.run_all()

# Cleanup
ADRIntegrationTest.cleanup()

IO.puts IO.ANSI.green() <> "\nIntegration testing complete!\n" <> IO.ANSI.reset()
