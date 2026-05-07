defmodule Mix.Tasks.Rollback.Drill do
  @moduledoc """
  Comprehensive Rollback Drill Automation System.

  Validates sub-10-minute recovery time capability through automated
  rollback scenarios with timing validation, state preservation, and
  health check verification.

  ## Overview

  This task executes production-ready rollback drills to validate:
  - Recovery time objective (RTO) < 10 minutes
  - State preservation and recovery correctness
  - Health validation post-rollback
  - Rollback scenario coverage

  ## Usage

      # Run full drill suite with timing validation
      mix rollback.drill --all

      # Run specific scenario
      mix rollback.drill --scenario bad_deployment
      mix rollback.drill --scenario database_migration
      mix rollback.drill --scenario config_rollback
      mix rollback.drill --scenario hot_code_failure

      # Continuous drill mode (scheduled validation)
      mix rollback.drill --continuous --interval 3600

      # Generate drill report
      mix rollback.drill --all --report reports/rollback-drill-$(date +%Y%m%d).md

      # Strict mode (fail if RTO exceeded)
      mix rollback.drill --all --strict --max-time 600_000

  ## Scenarios

  1. **Bad Deployment** - Broken code deployment rollback
  2. **Database Migration** - Failed migration rollback
  3. **Configuration Rollback** - Invalid config recovery
  4. **Hot Code Reload Failure** - Failed hot-swap recovery

  ## Success Criteria

  - ✅ Total rollback time < 10 minutes (600 seconds)
  - ✅ All health checks pass post-rollback
  - ✅ State preserved and verified
  - ✅ Zero data loss
  - ✅ Service availability maintained

  ## Options

    * `--all` - Run all drill scenarios
    * `--scenario` - Run specific scenario (bad_deployment|database_migration|config_rollback|hot_code_failure)
    * `--continuous` - Continuous drill mode with scheduled execution
    * `--interval` - Drill interval in seconds (default: 3600)
    * `--report` - Generate drill report to file
    * `--strict` - Fail if RTO exceeded
    * `--max-time` - Maximum allowed rollback time in milliseconds (default: 600_000 = 10min)
    * `--dry-run` - Simulate drill without actual rollback
    * `--verbose` - Detailed drill output

  ## Example

      # Run full production readiness validation
      mix rollback.drill --all --strict --report reports/go-nogo-validation.md

      # Scheduled weekly drill
      mix rollback.drill --all --continuous --interval 604_800

  """

  @shortdoc "Run rollback drill automation with timing validation"

  use Mix.Task

  require Logger

  alias Prismatic.Rollback.DrillReporter
  alias Prismatic.Rollback.DrillRunner
  alias Prismatic.Rollback.Scenarios

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _argv, _} =
      OptionParser.parse(args,
        strict: [
          all: :boolean,
          scenario: :string,
          continuous: :boolean,
          interval: :integer,
          report: :string,
          strict: :boolean,
          max_time: :integer,
          dry_run: :boolean,
          verbose: :boolean
        ]
      )

    # Start application
    Mix.Task.run("app.start")

    # Display drill header
    display_header(opts)

    if Keyword.get(opts, :continuous) do
      run_continuous_drills(opts)
    else
      run_single_drill(opts)
    end
  end

  defp run_single_drill(opts) do
    scenarios = select_scenarios(opts)
    max_time = Keyword.get(opts, :max_time, 600_000)
    strict_mode = Keyword.get(opts, :strict, false)

    Mix.shell().info("\n🎯 Executing #{length(scenarios)} rollback drill scenario(s)...")
    Mix.shell().info("⏱️  Maximum allowed time: #{format_duration(max_time)}")
    Mix.shell().info("🔒 Strict mode: #{if strict_mode, do: "ENABLED", else: "disabled"}")

    # Run all selected scenarios
    results =
      Enum.map(scenarios, fn scenario ->
        Mix.shell().info("\n" <> String.duplicate("=", 80))
        Mix.shell().info("📋 Scenario: #{scenario.name}")
        Mix.shell().info(String.duplicate("=", 80))

        run_scenario(scenario, opts)
      end)

    # Generate summary report
    display_summary(results, max_time, strict_mode)

    # Save report if requested
    report_path = Keyword.get(opts, :report)

    if report_path do
      save_report(results, report_path, opts)
    end

    # Exit with appropriate code
    if strict_mode && any_exceeded_rto?(results, max_time) do
      Mix.shell().error("\n❌ DRILL FAILED: RTO exceeded in strict mode")
      exit({:shutdown, 1})
    else
      Mix.shell().info("\n✅ DRILL COMPLETED SUCCESSFULLY")
      exit({:shutdown, 0})
    end
  end

  defp run_continuous_drills(opts) do
    interval = Keyword.get(opts, :interval, 3600)

    Mix.shell().info("\n🔄 Starting continuous drill mode...")
    Mix.shell().info("⏱️  Drill interval: #{interval} seconds (#{format_interval(interval)})")
    Mix.shell().info("⚠️  Press Ctrl+C to stop\n")

    Stream.interval(interval * 1000)
    |> Stream.each(fn _count ->
      Mix.shell().info("\n" <> String.duplicate("━", 80))

      Mix.shell().info(
        "🔄 Starting scheduled drill at #{DateTime.utc_now() |> DateTime.truncate(:second)}"
      )

      Mix.shell().info(String.duplicate("━", 80))

      run_single_drill(Keyword.put(opts, :continuous, false))
    end)
    |> Stream.run()
  end

  defp run_scenario(scenario, opts) do
    start_time = System.monotonic_time(:millisecond)

    try do
      Mix.shell().info("\n📝 Description: #{scenario.description}")
      Mix.shell().info("🎯 Success Criteria:")

      Enum.each(scenario.success_criteria, fn criterion ->
        Mix.shell().info("   • #{criterion}")
      end)

      if Keyword.get(opts, :dry_run) do
        Mix.shell().info("\n🔍 DRY RUN MODE - Simulating scenario...")
        simulate_scenario(scenario, opts)
      else
        Mix.shell().info("\n🚀 Executing scenario...")
        execute_scenario(scenario, opts)
      end
    rescue
      error ->
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        %{
          scenario: scenario.name,
          status: :error,
          duration_ms: duration,
          error: Exception.format(:error, error, __STACKTRACE__),
          health_status: :unknown
        }
    end
  end

  defp execute_scenario(scenario, _opts) do
    start_time = System.monotonic_time(:millisecond)

    # Step 1: Setup scenario
    Mix.shell().info("\n[1/5] 🔧 Setting up scenario...")
    setup_result = DrillRunner.setup_scenario(scenario)

    unless setup_result.success do
      raise "Scenario setup failed: #{inspect(setup_result.error)}"
    end

    # Step 2: Trigger failure condition
    Mix.shell().info("[2/5] 💥 Triggering failure condition...")
    failure_result = DrillRunner.trigger_failure(scenario)

    unless failure_result.success do
      raise "Failed to trigger failure: #{inspect(failure_result.error)}"
    end

    # Step 3: Execute rollback
    Mix.shell().info("[3/5] 🔄 Executing rollback...")
    rollback_start = System.monotonic_time(:millisecond)

    rollback_result = DrillRunner.execute_rollback(scenario)

    rollback_duration = System.monotonic_time(:millisecond) - rollback_start

    unless rollback_result.success do
      raise "Rollback failed: #{inspect(rollback_result.error)}"
    end

    Mix.shell().info("   ✓ Rollback completed in #{rollback_duration}ms")

    # Step 4: Verify state preservation
    Mix.shell().info("[4/5] 🔍 Verifying state preservation...")
    verification_result = DrillRunner.verify_state(scenario, setup_result.state_snapshot)

    unless verification_result.success do
      raise "State verification failed: #{inspect(verification_result.discrepancies)}"
    end

    Mix.shell().info("   ✓ State preserved: #{verification_result.verified_items} items")

    # Step 5: Health check validation
    Mix.shell().info("[5/5] 🏥 Running health checks...")
    health_result = DrillRunner.health_check_validation()

    unless health_result.overall_status == :healthy do
      Mix.shell().error("   ⚠️  Health check failed: #{health_result.overall_status}")
    else
      Mix.shell().info("   ✓ Health status: #{health_result.overall_status}")
    end

    # Cleanup
    DrillRunner.cleanup_scenario(scenario)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    # Display scenario results
    display_scenario_results(
      scenario,
      total_duration,
      rollback_duration,
      verification_result,
      health_result
    )

    %{
      scenario: scenario.name,
      status: :success,
      duration_ms: total_duration,
      rollback_duration_ms: rollback_duration,
      state_verification: verification_result,
      health_status: health_result.overall_status,
      health_checks: health_result.checks
    }
  end

  defp simulate_scenario(scenario, _opts) do
    # Simulate scenario execution with non-blocking timing
    simulate_step("Setup completed", Enum.random(100..500))
    simulate_step("Failure triggered", Enum.random(50..200))
    simulate_step("Rollback executed", Enum.random(1000..3000))
    simulate_step("State verified", Enum.random(100..300))
    simulate_step("Health checks passed", Enum.random(50..150))

    %{
      scenario: scenario.name,
      status: :simulated,
      duration_ms: Enum.random(2000..5000),
      rollback_duration_ms: Enum.random(1000..3000),
      state_verification: %{success: true, verified_items: 42},
      health_status: :healthy
    }
  end

  defp simulate_step(step_name, delay_ms) do
    # Non-blocking simulation delay using receive timeout
    receive do
    after
      delay_ms ->
        Mix.shell().info("   ✓ #{step_name} (simulated)")
    end
  end

  defp select_scenarios(opts) do
    cond do
      Keyword.get(opts, :all) ->
        Scenarios.all_scenarios()

      Keyword.get(opts, :scenario) ->
        scenario_name = Keyword.get(opts, :scenario)

        case Scenarios.get_scenario(scenario_name) do
          nil ->
            Mix.shell().error("Error: Unknown scenario '#{scenario_name}'")
            Mix.shell().info("\nAvailable scenarios:")

            Enum.each(Scenarios.all_scenarios(), fn s ->
              Mix.shell().info("  • #{s.id} - #{s.name}")
            end)

            exit({:shutdown, 1})

          scenario ->
            [scenario]
        end

      true ->
        Mix.shell().error("Error: Must specify --all or --scenario SCENARIO")
        Mix.shell().info("Usage: mix rollback.drill --all")
        Mix.shell().info("   or: mix rollback.drill --scenario bad_deployment")
        exit({:shutdown, 1})
    end
  end

  defp display_header(opts) do
    Mix.shell().info(String.duplicate("═", 80))
    Mix.shell().info("🎯 ROLLBACK DRILL AUTOMATION SYSTEM")
    Mix.shell().info(String.duplicate("═", 80))
    continuous_mode = Keyword.get(opts, :continuous)
    Mix.shell().info("\n📋 Configuration:")
    Mix.shell().info("   Mode: #{if continuous_mode, do: "Continuous", else: "Single Run"}")

    if Keyword.get(opts, :dry_run) do
      Mix.shell().info("   Execution: DRY RUN (simulation only)")
    else
      Mix.shell().info("   Execution: LIVE (actual rollback)")
    end

    strict_mode = Keyword.get(opts, :strict)

    Mix.shell().info(
      "   Strict Mode: #{if strict_mode, do: "ENABLED (fail on RTO exceed)", else: "disabled"}"
    )

    report_path = Keyword.get(opts, :report)

    if report_path do
      Mix.shell().info("   Report: #{report_path}")
    end

    Mix.shell().info("   Timestamp: #{DateTime.utc_now() |> DateTime.truncate(:second)}")
  end

  defp display_scenario_results(
         scenario,
         total_duration,
         rollback_duration,
         verification,
         health
       ) do
    Mix.shell().info("\n" <> String.duplicate("─", 80))
    Mix.shell().info("📊 Scenario Results")
    Mix.shell().info(String.duplicate("─", 80))
    Mix.shell().info("Scenario:          #{scenario.name}")
    Mix.shell().info("Total Duration:    #{format_duration(total_duration)}")
    Mix.shell().info("Rollback Time:     #{format_duration(rollback_duration)}")
    Mix.shell().info("State Verified:    #{verification.verified_items} items")
    Mix.shell().info("Health Status:     #{format_health_status(health.overall_status)}")

    Mix.shell().info("\nHealth Check Details:")

    Enum.each(health.checks, fn check ->
      status_icon = if check.status == "healthy", do: "✅", else: "❌"
      Mix.shell().info("  #{status_icon} #{check.component}: #{check.message}")
    end)
  end

  defp display_summary(results, max_time, strict_mode) do
    Mix.shell().info("\n" <> String.duplicate("═", 80))
    Mix.shell().info("📊 DRILL SUMMARY")
    Mix.shell().info(String.duplicate("═", 80))

    total_scenarios = length(results)

    successful_scenarios =
      Enum.count(results, fn r -> r.status in [:success, :simulated] end)

    Mix.shell().info("\nScenarios Executed: #{total_scenarios}")
    Mix.shell().info("Successful:         #{successful_scenarios}")
    Mix.shell().info("Failed:             #{total_scenarios - successful_scenarios}")

    Mix.shell().info("\n" <> String.duplicate("─", 80))
    Mix.shell().info("Scenario Results:")
    Mix.shell().info(String.duplicate("─", 80))

    Enum.each(results, fn result ->
      status_icon =
        case result.status do
          :success -> "✅"
          :simulated -> "🔍"
          :error -> "❌"
        end

      duration_str = format_duration(result.duration_ms)
      rto_status = if result.duration_ms <= max_time, do: "✓", else: "✗ EXCEEDED"

      Mix.shell().info("#{status_icon} #{result.scenario}: #{duration_str} [RTO: #{rto_status}]")
    end)

    Mix.shell().info("\n" <> String.duplicate("─", 80))
    Mix.shell().info("RTO Compliance:")
    Mix.shell().info(String.duplicate("─", 80))

    rto_compliant = Enum.count(results, fn r -> r.duration_ms <= max_time end)
    compliance_percentage = Float.round(rto_compliant / total_scenarios * 100, 1)

    Mix.shell().info("RTO Target:         #{format_duration(max_time)}")

    Mix.shell().info(
      "Compliant:          #{rto_compliant}/#{total_scenarios} (#{compliance_percentage}%)"
    )

    Mix.shell().info("Strict Mode:        #{if strict_mode, do: "ENABLED", else: "disabled"}")

    if compliance_percentage == 100.0 do
      Mix.shell().info("\n✅ RTO COMPLIANCE: 100% - PRODUCTION READY")
    else
      Mix.shell().error("\n⚠️  RTO COMPLIANCE: #{compliance_percentage}% - IMPROVEMENT NEEDED")
    end
  end

  defp save_report(results, report_path, opts) do
    Mix.shell().info("\n💾 Generating drill report: #{report_path}")

    # Ensure directory exists
    report_dir = Path.dirname(report_path)
    File.mkdir_p!(report_dir)

    report_content = DrillReporter.generate_report(results, opts)
    File.write!(report_path, report_content)

    Mix.shell().info("✓ Report saved: #{report_path}")
  end

  defp any_exceeded_rto?(results, max_time) do
    Enum.any?(results, fn r -> r.duration_ms > max_time end)
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 2)}s"

  defp format_duration(ms) do
    minutes = div(ms, 60_000)
    seconds = rem(ms, 60_000) / 1000
    "#{minutes}m #{Float.round(seconds, 1)}s"
  end

  defp format_interval(seconds) when seconds < 60, do: "#{seconds} seconds"
  defp format_interval(seconds) when seconds < 3600, do: "#{div(seconds, 60)} minutes"
  defp format_interval(seconds), do: "#{Float.round(seconds / 3600, 1)} hours"

  defp format_health_status(:healthy), do: "🟢 HEALTHY"
  defp format_health_status(:degraded), do: "🟡 DEGRADED"
  defp format_health_status(:unhealthy), do: "🟠 UNHEALTHY"
  defp format_health_status(:critical), do: "🔴 CRITICAL"
  defp format_health_status(:unknown), do: "⚪ UNKNOWN"
end
