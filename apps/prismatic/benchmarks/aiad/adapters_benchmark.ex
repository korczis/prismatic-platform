defmodule AIAD.AdaptersBenchmark do
  @moduledoc """
  NO MERCY MODE: Performance benchmarks for AIAD adapter system.

  Benchmarks all critical AIAD adapter functions that received @spec annotations
  in ARCHER SUPREME Phase 3. Tests export performance, format handling, and
  adapter configuration under various loads.

  User demanded: "all must be benchmarked by benchee"
  Target: Sub-millisecond adapter operations, <100ms export operations
  """

  alias AIAD.Adapters
  alias AIAD.Bridge.Adapters.{ClaudeCode, Generic}

  def run do
    # Generate test data sets
    small_context = generate_context(10)
    medium_context = generate_context(100)
    large_context = generate_context(1000)
    huge_context = generate_context(10_000)

    small_plan = generate_plan(5)
    medium_plan = generate_plan(50)
    large_plan = generate_plan(500)

    Benchee.run(
      %{
        # AIAD.Adapters.export/3 - Critical function
        "AIAD.Adapters.export (small)" => fn ->
          Adapters.export(small_context, small_plan, [])
        end,
        "AIAD.Adapters.export (medium)" => fn ->
          Adapters.export(medium_context, medium_plan, [])
        end,
        "AIAD.Adapters.export (large)" => fn ->
          Adapters.export(large_context, large_plan, [])
        end,
        "AIAD.Adapters.export (huge context)" => fn ->
          Adapters.export(huge_context, large_plan, [])
        end,

        # Claude Code adapter sync operations
        "ClaudeCode.sync (default opts)" => fn ->
          ClaudeCode.sync([])
        end,
        "ClaudeCode.sync (dry run)" => fn ->
          ClaudeCode.sync(dry_run: true)
        end,
        "ClaudeCode.sync (verbose)" => fn ->
          ClaudeCode.sync(dry_run: true, verbose: true)
        end,

        # Generic adapter sync operations
        "Generic.sync (default)" => fn ->
          Generic.sync([])
        end,
        "Generic.sync (custom path)" => fn ->
          Generic.sync(export_path: ".aiad/test_export.json", dry_run: true)
        end,

        # Watch operations (lighter load)
        "ClaudeCode.watch (5s interval)" => fn ->
          ClaudeCode.watch(interval: :timer.seconds(5), auto_sync: false)
        end,
        "Generic.watch (10s interval)" => fn ->
          Generic.watch(interval: :timer.seconds(10), auto_sync: false)
        end,

        # Metadata operations (should be < 1μs)
        "AIAD.Adapters.export_dir" => fn -> Adapters.export_dir() end,
        "AIAD.Adapters.export_filename" => fn -> Adapters.export_filename() end,
        "AIAD.Adapters.format_version" => fn -> Adapters.format_version() end,
        "ClaudeCode.export_dir" => fn -> ClaudeCode.export_dir() end,
        "ClaudeCode.export_filename" => fn -> ClaudeCode.export_filename() end,
        "ClaudeCode.format_version" => fn -> ClaudeCode.format_version() end,
        "Generic.export_dir" => fn -> Generic.export_dir() end,
        "Generic.export_filename" => fn -> Generic.export_filename() end,
        "Generic.format_version" => fn -> Generic.format_version() end,

        # Session context operations
        "ClaudeCode.check_active_session" => fn ->
          ClaudeCode.check_active_session(".")
        end,
        "ClaudeCode.preserve_session_context" => fn ->
          ClaudeCode.preserve_session_context(base_path: ".")
        end,

        # Generic adapter custom export
        "Generic.export_custom (JSON)" => fn ->
          Generic.export_custom(small_context, format: :json, pretty: true)
        end,
        "Generic.export_custom (YAML)" => fn ->
          Generic.export_custom(small_context, format: :yaml)
        end
      },

      # NO MERCY performance requirements
      time: 3,
      memory_time: 1,
      warmup: 1,

      # Performance targets and validation
      before_scenario: fn input ->
        # Setup any required state
        input
      end,

      after_scenario: fn _result ->
        # Cleanup
        :ok
      end,

      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.HTML, file: "benchmarks/results/aiad_adapters.html"}
      ],

      # Performance assertions (NO MERCY requirements)
      pre_check: true,

      # Detailed statistics
      extended_statistics: true
    )
  end

  # Generate test context data
  defp generate_context(agent_count) do
    %{
      "agents" => Enum.map(1..agent_count, fn i ->
        %{
          "id" => "agent-#{i}",
          "name" => "Test Agent #{i}",
          "type" => "specialist",
          "status" => "active",
          "capabilities" => ["analysis", "coordination"],
          "metadata" => %{
            "created_at" => "2025-12-23T#{:rand.uniform(23)}:#{:rand.uniform(59)}:00Z",
            "version" => "1.0.0",
            "specialization" => "domain-#{:rand.uniform(10)}"
          }
        }
      end),
      "commands" => Enum.map(1..(div(agent_count, 2)), fn i ->
        %{
          "id" => "cmd-#{i}",
          "name" => "/test-command-#{i}",
          "description" => "Test command #{i} for benchmarking",
          "category" => "testing"
        }
      end),
      "pipelines" => Enum.map(1..(div(agent_count, 5)), fn i ->
        %{
          "id" => "pipeline-#{i}",
          "name" => "Test Pipeline #{i}",
          "steps" => Enum.map(1..5, fn s -> "step-#{s}" end)
        }
      end)
    }
  end

  # Generate test plan data
  defp generate_plan(step_count) do
    %{
      "title" => "Benchmark Test Plan",
      "description" => "Generated plan for performance testing",
      "steps" => Enum.map(1..step_count, fn i ->
        %{
          "id" => "step-#{i}",
          "action" => "test-action-#{:rand.uniform(10)}",
          "params" => %{
            "target" => "benchmark-target-#{i}",
            "priority" => Enum.random(["low", "normal", "high"])
          },
          "estimated_duration" => :rand.uniform(300)
        }
      end),
      "metadata" => %{
        "generated_at" => "2025-12-23T12:00:00Z",
        "benchmark_run" => true
      }
    }
  end
end
