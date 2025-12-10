defmodule Mix.Tasks.Mycelialize.Propagate do
  @moduledoc """
  Execute MYCELIALIZE Phase 3: Pattern Propagation across AIAD, Blackboard, and MCP domains.

  ## Usage

      # Full propagation (all domains)
      mix mycelialize.propagate

      # Specific propagation targets
      mix mycelialize.propagate --agents
      mix mycelialize.propagate --commands
      mix mycelialize.propagate --pipelines
      mix mycelialize.propagate --health

      # Combined targets
      mix mycelialize.propagate --agents --commands

      # With verbose output
      mix mycelialize.propagate --verbose

  ## Propagation Targets

  - **agents** - Propagate 257 AIAD agent specifications to Blackboard frames
    - Chemical signal: nutrient_abundant (agent availability)

  - **commands** - Propagate 94 command definitions to MCP tool mappings
    - Chemical signal: assembly_call (coordination request)

  - **pipelines** - Propagate 31 pipeline definitions across domains
    - Chemical signal: growth_opportunity (capability expansion)

  - **health** - Propagate health monitoring patterns to all domains
    - Chemical signal: network_stress (when issues detected)

  ## Performance Targets

  - Propagation success rate: 95%+
  - Propagation latency: <100ms per entity
  - Zero regressions

  ## Examples

      # Execute full pattern propagation campaign
      mix mycelialize.propagate

      # Propagate only agents with verbose output
      mix mycelialize.propagate --agents --verbose

      # Check propagation status
      mix mycelialize.propagate --status
  """

  use Mix.Task

  @shortdoc "Execute mycelial pattern propagation across AIAD/Blackboard/MCP"

  @switches [
    agents: :boolean,
    commands: :boolean,
    pipelines: :boolean,
    health: :boolean,
    verbose: :boolean,
    status: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _} = OptionParser.parse(args, switches: @switches)

    # Start application
    Mix.Task.run("app.start", ["--no-start"])
    {:ok, _} = Application.ensure_all_started(:prismatic)

    # Ensure propagator is running
    ensure_propagator_started()

    verbose = Keyword.get(opts, :verbose, false)

    cond do
      Keyword.get(opts, :status) ->
        show_status(verbose)

      has_specific_targets?(opts) ->
        run_specific_propagations(opts, verbose)

      true ->
        run_full_propagation(verbose)
    end
  end

  defp ensure_propagator_started do
    case GenServer.whereis(Prismatic.Mycelium.PatternPropagator) do
      nil ->
        {:ok, _pid} = Prismatic.Mycelium.PatternPropagator.start_link()
        :ok

      _pid ->
        :ok
    end
  end

  defp has_specific_targets?(opts) do
    Keyword.get(opts, :agents, false) or
      Keyword.get(opts, :commands, false) or
      Keyword.get(opts, :pipelines, false) or
      Keyword.get(opts, :health, false)
  end

  defp run_full_propagation(verbose) do
    Mix.shell().info("""

    ============================================================
    MYCELIALIZE Phase 3: Full Pattern Propagation
    ============================================================
    Executing cross-domain pattern propagation campaign...

    Targets:
      - Agents (257) -> Blackboard frames
      - Commands (94) -> MCP tool mappings
      - Pipelines (31) -> Cross-domain coordination
      - Health patterns -> All domains

    """)

    start_time = System.monotonic_time(:millisecond)

    case Prismatic.Mycelium.PatternPropagator.propagate_all() do
      {:ok, report} ->
        latency = System.monotonic_time(:millisecond) - start_time
        display_propagation_report(report, latency, verbose)

      {:error, reason} ->
        Mix.shell().error("Propagation failed: #{inspect(reason)}")
    end
  end

  defp run_specific_propagations(opts, verbose) do
    Mix.shell().info("""

    ============================================================
    MYCELIALIZE Phase 3: Targeted Pattern Propagation
    ============================================================
    """)

    results = []

    results =
      if Keyword.get(opts, :agents) do
        result = run_agent_propagation(verbose)
        [result | results]
      else
        results
      end

    results =
      if Keyword.get(opts, :commands) do
        result = run_command_propagation(verbose)
        [result | results]
      else
        results
      end

    results =
      if Keyword.get(opts, :pipelines) do
        result = run_pipeline_propagation(verbose)
        [result | results]
      else
        results
      end

    results =
      if Keyword.get(opts, :health) do
        result = run_health_propagation(verbose)
        [result | results]
      else
        results
      end

    display_summary(Enum.reverse(results))
  end

  defp run_agent_propagation(verbose) do
    Mix.shell().info("Propagating agents to Blackboard...")
    start_time = System.monotonic_time(:millisecond)

    case Prismatic.Mycelium.PatternPropagator.propagate_agents() do
      {:ok, count} ->
        latency = System.monotonic_time(:millisecond) - start_time

        if verbose do
          Mix.shell().info("  Agents propagated: #{count}")
          Mix.shell().info("  Latency: #{latency}ms")
          Mix.shell().info("  Signal emitted: nutrient_abundant")
        end

        {:agents, :ok, count, latency}

      {:error, reason} ->
        Mix.shell().error("  Agent propagation failed: #{inspect(reason)}")
        {:agents, :error, 0, 0}
    end
  end

  defp run_command_propagation(verbose) do
    Mix.shell().info("Propagating commands to MCP...")
    start_time = System.monotonic_time(:millisecond)

    case Prismatic.Mycelium.PatternPropagator.propagate_commands() do
      {:ok, count} ->
        latency = System.monotonic_time(:millisecond) - start_time

        if verbose do
          Mix.shell().info("  Commands propagated: #{count}")
          Mix.shell().info("  Latency: #{latency}ms")
          Mix.shell().info("  Signal emitted: assembly_call")
        end

        {:commands, :ok, count, latency}

      {:error, reason} ->
        Mix.shell().error("  Command propagation failed: #{inspect(reason)}")
        {:commands, :error, 0, 0}
    end
  end

  defp run_pipeline_propagation(verbose) do
    Mix.shell().info("Propagating pipelines across domains...")
    start_time = System.monotonic_time(:millisecond)

    case Prismatic.Mycelium.PatternPropagator.propagate_pipelines() do
      {:ok, count} ->
        latency = System.monotonic_time(:millisecond) - start_time

        if verbose do
          Mix.shell().info("  Pipelines propagated: #{count}")
          Mix.shell().info("  Latency: #{latency}ms")
          Mix.shell().info("  Signal emitted: growth_opportunity")
        end

        {:pipelines, :ok, count, latency}

      {:error, reason} ->
        Mix.shell().error("  Pipeline propagation failed: #{inspect(reason)}")
        {:pipelines, :error, 0, 0}
    end
  end

  defp run_health_propagation(verbose) do
    Mix.shell().info("Propagating health patterns...")
    start_time = System.monotonic_time(:millisecond)

    case Prismatic.Mycelium.PatternPropagator.propagate_health_patterns() do
      {:ok, count} ->
        latency = System.monotonic_time(:millisecond) - start_time

        if verbose do
          Mix.shell().info("  Health patterns propagated: #{count}")
          Mix.shell().info("  Latency: #{latency}ms")
        end

        {:health, :ok, count, latency}

      {:error, reason} ->
        Mix.shell().error("  Health propagation failed: #{inspect(reason)}")
        {:health, :error, 0, 0}
    end
  end

  defp show_status(verbose) do
    case Prismatic.Mycelium.PatternPropagator.get_status() do
      {:ok, status} ->
        display_status(status, verbose)

      {:error, reason} ->
        Mix.shell().error("Failed to get status: #{inspect(reason)}")
    end
  end

  defp display_propagation_report(report, latency, verbose) do
    success_emoji = if report.totals.success_rate >= 95.0, do: "[OK]", else: "[!!]"

    Mix.shell().info("""

    ============================================================
    PROPAGATION COMPLETE #{success_emoji}
    ============================================================

    Propagation ID: #{report.propagation_id}
    Timestamp: #{report.timestamp}
    Total Duration: #{latency}ms

    RESULTS:
      Agents:    #{format_result(report.results.agents)}
      Commands:  #{format_result(report.results.commands)}
      Pipelines: #{format_result(report.results.pipelines)}
      Health:    #{format_result(report.results.health)}

    TOTALS:
      Frames Created: #{report.totals.frames_created}
      Success Rate:   #{report.totals.success_rate}%

    CHEMICAL SIGNALS EMITTED:
      - nutrient_abundant (agent availability)
      - assembly_call (coordination request)
      - growth_opportunity (capability expansion)
      - network_synced (propagation complete)
    """)

    if verbose do
      display_detailed_metrics(report.metrics)
    end
  end

  defp format_result({:ok, count}), do: "#{count} propagated [OK]"
  defp format_result({:error, reason}), do: "FAILED - #{inspect(reason)}"
  defp format_result(other), do: inspect(other)

  defp display_summary(results) do
    total_count =
      Enum.reduce(results, 0, fn {_, status, count, _}, acc ->
        if status == :ok, do: acc + count, else: acc
      end)

    total_latency =
      Enum.reduce(results, 0, fn {_, _, _, latency}, acc ->
        acc + latency
      end)

    success_count = Enum.count(results, fn {_, status, _, _} -> status == :ok end)
    total_count_targets = length(results)

    Mix.shell().info("""

    ============================================================
    PROPAGATION SUMMARY
    ============================================================

    Targets:   #{success_count}/#{total_count_targets} successful
    Entities:  #{total_count} propagated
    Duration:  #{total_latency}ms

    """)
  end

  defp display_status(status, verbose) do
    Mix.shell().info("""

    ============================================================
    MYCELIAL PROPAGATION STATUS
    ============================================================

    Propagator ID: #{status.propagator_id}
    Started At:    #{status.started_at}
    Uptime:        #{status.uptime_seconds} seconds

    PROPAGATION STATE:
      Agents:    #{format_prop_state(status.propagation_state.agents)}
      Commands:  #{format_prop_state(status.propagation_state.commands)}
      Pipelines: #{format_prop_state(status.propagation_state.pipelines)}
      Health:    #{format_prop_state(status.propagation_state.health)}

    HEALTH:
      Overall: #{status.health.overall}
      Last Check: #{status.health.last_check || "Never"}

    """)

    if verbose do
      display_detailed_metrics(status.metrics)
    end
  end

  defp format_prop_state(%{status: status, count: count, last_run: last_run}) do
    status_str = String.upcase(to_string(status))
    last_run_str = if last_run, do: "#{last_run}", else: "Never"
    "#{status_str} (#{count} entities, last: #{last_run_str})"
  end

  defp format_prop_state(state), do: inspect(state)

  defp display_detailed_metrics(metrics) do
    Mix.shell().info("""
    DETAILED METRICS:
      Total Propagations:     #{metrics.total_propagations}
      Successful:             #{metrics.successful_propagations}
      Failed:                 #{metrics.failed_propagations}
      Total Frames Created:   #{metrics.total_frames_created}
      Signals Emitted:        #{metrics.signals_emitted}
      Average Latency:        #{Float.round(metrics.avg_latency_ms, 2)}ms
    """)
  end
end
