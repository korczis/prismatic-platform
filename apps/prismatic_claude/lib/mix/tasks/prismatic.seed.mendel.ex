defmodule Mix.Tasks.Prismatic.Seed.Mendel do
  @moduledoc """
  # Seed Demo Data for Mendel Meta-Agent Testing

  Initializes demo societies, agents, and runs to test the complete
  orchestration system including Mendel's learning capabilities.

  ## Usage

      mix prismatic.seed.mendel

  ## What This Creates

  1. **Demo Society "Lamas"** - Test society with multiple agent types
  2. **Multi-step Run** - Complex run with dependencies and retries
  3. **Stress Test Run** - High volume to trigger Mendel learning
  4. **Error Test Run** - Failures to test rollback mechanisms

  ## Test Scenarios

  - Basic orchestration with fast/slow agents
  - Timeout handling with TTL violations
  - Retry mechanisms with intermittent failures
  - Mendel learning from performance patterns
  - PubSub heartbeat and event streaming
  - Blackboard persistence (if available)

  """

  use Mix.Task
  require Logger

  @shortdoc "Initialize demo data for Mendel meta-agent testing"

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Seed.Mendel.run(arg_1)
    result

    iex> Mix.Tasks.Prismatic.Seed.Mendel.run(arg_2)
    result

    iex> Mix.Tasks.Prismatic.Seed.Mendel.run(arg_3)
    result
  """
  def run(args) do
    # Start the application to ensure all processes are running
    Mix.Task.run("app.start")

    # Parse arguments
    opts = parse_args(args)

    Logger.info("🌱 Seeding Mendel demo data...")

    # Wait for system to be ready
    ensure_system_ready()

    # Create demo runs
    create_basic_demo_run(opts)
    create_stress_test_run(opts)
    create_error_test_run(opts)
    create_timeout_test_run(opts)

    # Show status
    display_system_status()

    Logger.info("✅ Mendel seeding complete! Monitor at /dashboard or check logs for heartbeat")
  end

  defp parse_args(args) do
    {opts, _, _} = OptionParser.parse(args,
      switches: [
        society: :string,
        runs: :integer,
        verbose: :boolean
      ],
      aliases: [
        s: :society,
        n: :runs,
        v: :verbose
      ]
    )

    %{
      society: Keyword.get(opts, :society, "Lamas"),
      num_runs: Keyword.get(opts, :runs, 1),
      verbose: Keyword.get(opts, :verbose, false)
    }
  end

  defp ensure_system_ready do
    # Check that orchestrator is running
    case Process.whereis(PrismaticAgents.Orchestrator) do
      nil ->
        Logger.error("❌ Orchestrator not running. Start with: iex -S mix phx.server")
        System.halt(1)

      _pid ->
        Logger.info("✅ Orchestrator is running")
    end

    # Check that Mendel is running
    case Process.whereis(Prismatic.Agents.Mendel) do
      nil ->
        Logger.warning("⚠️ Mendel meta-agent not running - learning disabled")

      _pid ->
        Logger.info("✅ Mendel meta-agent is running")
    end

    # ARCHER SUPREME DELTA SQUAD FIX: Poll-based readiness check
    # Replace Process.sleep with actual system readiness polling
    wait_for_system_ready(10)
  end

  defp wait_for_system_ready(retries_left) when retries_left > 0 do
    # Check if Orchestrator is responsive
    case Process.whereis(PrismaticAgents.Orchestrator) do
      nil ->
        receive do
        after
          100 -> wait_for_system_ready(retries_left - 1)
        end
      _pid ->
        # Verify Orchestrator is actually responsive
        try do
          PrismaticAgents.Orchestrator.get_health_metrics()
          Logger.info("✅ System ready for seeding")
        catch
          _, _ ->
            receive do
            after
              100 -> wait_for_system_ready(retries_left - 1)
            end
        end
    end
  end

  defp wait_for_system_ready(0) do
    Logger.warning("⚠️ System may not be fully ready - proceeding anyway")
  end

  defp create_basic_demo_run(opts) do
    Logger.info("🚀 Creating basic demo run for society: #{opts.society}")

    {:ok, run_id} = PrismaticAgents.Orchestrator.start_run(
      "Basic Demo: Fast and Slow Agent Coordination",
      opts.society,
      %{
        "step1" => [],
        "step2" => ["step1"],
        "step3" => ["step1", "step2"]
      }
    )

    # Add steps with different characteristics
    {:ok, step1_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Fast, "fast-1"},
      %{"task" => "Initialize", "priority" => "high"},
      ttl_ms: 5_000
    )

    {:ok, step2_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Slow, "slow-1"},
      %{"task" => "Process", "data" => "sample_data", "complexity" => 7},
      ttl_ms: 10_000
    )

    {:ok, step3_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Variable, "var-1"},
      %{"mode" => "random", "task" => "Finalize"},
      ttl_ms: 8_000
    )

    log_run_created("Basic Demo", run_id, [step1_id, step2_id, step3_id], opts)
  end

  defp create_stress_test_run(opts) do
    Logger.info("💪 Creating stress test run with high concurrency")

    {:ok, run_id} = PrismaticAgents.Orchestrator.start_run(
      "Stress Test: High Volume Agent Execution",
      opts.society,
      %{}  # Parallel execution, no dependencies
    )

    # Create many parallel steps to test concurrency limits
    step_ids = Enum.map(1..8, fn i ->
      agent_type = case rem(i, 3) do
        0 -> {Prismatic.DemoAgent.Fast, "fast-#{i}"}
        1 -> {Prismatic.DemoAgent.Slow, "slow-#{i}"}
        2 -> {Prismatic.DemoAgent.Variable, "var-#{i}"}
      end

      input = %{
        "batch_id" => "stress_test",
        "item_number" => i,
        "mode" => Enum.random(["fast", "slow", "random"])
      }

      {:ok, step_id} = PrismaticAgents.Orchestrator.enqueue_step(
        run_id,
        agent_type,
        input,
        ttl_ms: 15_000
      )

      step_id
    end)

    log_run_created("Stress Test", run_id, step_ids, opts)
  end

  defp create_error_test_run(opts) do
    Logger.info("💥 Creating error test run to trigger retry mechanisms")

    {:ok, run_id} = PrismaticAgents.Orchestrator.start_run(
      "Error Test: Retry and Failure Handling",
      opts.society,
      %{}
    )

    # Steps designed to test error handling
    {:ok, step1_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Variable, "error-1"},
      %{"mode" => "error"},  # Guaranteed failure
      ttl_ms: 5_000
    )

    {:ok, step2_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Slow, "retry-1"},
      %{"task" => "retry_test"},  # 20% failure rate
      ttl_ms: 10_000
    )

    {:ok, step3_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Variable, "recovery-1"},
      %{"mode" => "fast"},  # Should succeed after errors
      ttl_ms: 5_000
    )

    log_run_created("Error Test", run_id, [step1_id, step2_id, step3_id], opts)
  end

  defp create_timeout_test_run(opts) do
    Logger.info("⏰ Creating timeout test run to verify TTL mechanisms")

    {:ok, run_id} = PrismaticAgents.Orchestrator.start_run(
      "Timeout Test: TTL and Circuit Breaker Validation",
      opts.society,
      %{}
    )

    # Steps designed to test timeout handling
    {:ok, step1_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Timeout, "timeout-1"},
      %{"task" => "long_running"},
      ttl_ms: 2_000  # Short timeout, agent will exceed this
    )

    {:ok, step2_id} = PrismaticAgents.Orchestrator.enqueue_step(
      run_id,
      {Prismatic.DemoAgent.Fast, "recovery-1"},
      %{"task" => "quick_recovery"},
      ttl_ms: 5_000
    )

    log_run_created("Timeout Test", run_id, [step1_id, step2_id], opts)
  end

  defp log_run_created(test_name, run_id, step_ids, opts) do
    if opts.verbose do
      Logger.info("📋 #{test_name} created:")
      Logger.info("   Run ID: #{run_id}")
      Logger.info("   Steps: #{Enum.join(step_ids, ", ")}")
    else
      Logger.info("📋 #{test_name}: #{run_id} (#{length(step_ids)} steps)")
    end
  end

  defp display_system_status do
    Logger.info("📊 System Status After Seeding:")

    # Check orchestrator health
    case PrismaticAgents.Orchestrator.get_health_metrics() do
      {:ok, health_metrics} ->
        Logger.info("   🫀 Orchestrator: Healthy")
        Logger.info("      - Uptime: #{health_metrics.uptime_ms}ms")
        Logger.info("      - Active Tasks: #{health_metrics.active_tasks}")
        Logger.info("      - Queued Tasks: #{health_metrics.queued_tasks}")
        Logger.info("      - Success Rate: #{Float.round(health_metrics.success_rate * 100, 1)}%")

      error ->
        Logger.warning("   🫀 Orchestrator: Unable to get metrics - #{inspect(error)}")
    end

    # Check Mendel state
    case Process.whereis(Prismatic.Agents.Mendel) do
      nil ->
        Logger.warning("   🧬 Mendel: Not running")

      _pid ->
        try do
          mendel_state = Prismatic.Agents.Mendel.get_state()
          cycles = mendel_state.stats.cycles_completed

          Logger.info("   🧬 Mendel: Active (#{cycles} cycles completed)")
          Logger.info("      - Config Changes: #{mendel_state.stats.config_changes}")
          Logger.info("      - Rollbacks: #{mendel_state.stats.rollbacks_performed}")

          current_config = mendel_state.current_config
          Logger.info("      - Temperature: #{current_config.temperature}")
          Logger.info("      - Concurrency: #{current_config.concurrency_per_society}")
        catch
          _, _ -> Logger.warning("   🧬 Mendel: Running but not responding")
        end
    end

    # Display monitoring instructions
    Logger.info("📈 Monitoring:")
    Logger.info("   - Watch logs for 'prismatic:heartbeat' events (every 1s)")
    Logger.info("   - Monitor PubSub for 'prismatic:run:*' and 'prismatic:step:*' events")
    Logger.info("   - Check Mendel learning with: Prismatic.Agents.Mendel.get_state()")

    # Display next steps
    Logger.info("🎯 Next Steps:")
    Logger.info("   1. Open Phoenix server: http://localhost:4000")
    Logger.info("   2. Add heartbeat to LiveView with: <.heartbeat_indicator />")
    Logger.info("   3. Watch for Mendel config changes in logs")
    Logger.info("   4. Test manual overrides: Mendel.override_config(:temperature, 0.8)")
  end
end
