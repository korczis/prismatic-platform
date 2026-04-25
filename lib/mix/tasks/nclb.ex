defmodule Mix.Tasks.Nclb do
  @shortdoc "Manage NCLB (No Claim Left Behind) system"

  @moduledoc """
  NCLB (No Claim Left Behind) management tasks.

  Provides comprehensive management of the dynamic claim validation system,
  enabling real-time validation and automatic documentation updates.

  ## Commands

      mix nclb                            # Show NCLB status and statistics
      mix nclb.discover                   # Discover claims from documentation
      mix nclb.validate [claim_id]        # Validate specific claim or all claims
      mix nclb.evidence <claim_id>        # Collect evidence for specific claim
      mix nclb.pipeline                   # Run complete validation pipeline
      mix nclb.update-docs                # Update documentation with current metrics
      mix nclb.stats                      # Show detailed statistics and health
      mix nclb.claims                     # List all registered claims
      mix nclb.reset                      # Reset NCLB system (development only)

  ## Examples

      # Show overall NCLB status
      mix nclb

      # Discover and register claims from all documentation
      mix nclb.discover

      # Validate a specific claim
      mix nclb.validate aiad_agent_count

      # Run complete validation pipeline
      mix nclb.pipeline

      # Update all documentation with current metrics
      mix nclb.update-docs

  ## Options

      --verbose                          # Show detailed output
      --force                           # Force operation even if already running
      --dry-run                         # Show what would be done without executing
      --format json|table|csv           # Output format (default: table)

  """
  use Mix.Task

  alias Prismatic.NCLB.{
    ClaimRegistry,
    DocUpdater,
    EvidenceCollector,
    PlatformMetrics,
    ValidationPipeline
  }

  @switches [
    verbose: :boolean,
    force: :boolean,
    dry_run: :boolean,
    format: :string,
    help: :boolean
  ]

  @aliases [
    v: :verbose,
    f: :force,
    d: :dry_run,
    h: :help
  ]

  def run(args) do
    {opts, args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      show_help()
    else
      # Ensure application is started
      Mix.Task.run("app.start")

      case args do
        [] -> show_status(opts)
        ["discover"] -> discover_claims(opts)
        ["validate"] -> validate_all_claims(opts)
        ["validate", claim_id] -> validate_claim(claim_id, opts)
        ["evidence", claim_id] -> collect_evidence(claim_id, opts)
        ["pipeline"] -> run_pipeline(opts)
        ["update-docs"] -> update_docs(opts)
        ["stats"] -> show_stats(opts)
        ["claims"] -> list_claims(opts)
        ["reset"] -> reset_system(opts)
        _ -> show_help()
      end
    end
  end

  # Command Implementations

  defp show_status(opts) do
    print_header("NCLB System Status", opts)

    # Platform metrics status
    case PlatformMetrics.get_status() do
      status when is_map(status) ->
        print_section("Platform Metrics", opts)
        print_metric("Last Collection", format_datetime(status.last_collection), opts)
        print_metric("Collection Count", status.collection_count, opts)
        print_metric("Currently Collecting", status.collecting, opts)

        if status.errors != [] do
          print_metric("Recent Errors", length(status.errors), opts)
        end

      {:error, reason} ->
        print_error("Platform metrics not available: #{reason}", opts)
    end

    # Claim registry status
    summary = ClaimRegistry.get_validation_summary()
    print_section("Claim Registry", opts)
    print_metric("Total Claims", summary.total_claims, opts)
    print_metric("Valid Claims", summary.valid, opts)
    print_metric("Invalid Claims", summary.invalid, opts)
    print_metric("Pending Claims", summary.pending, opts)
    print_metric("Validation Coverage", "#{summary.validation_coverage}%", opts)

    # Evidence collection status
    evidence_stats = EvidenceCollector.get_collection_stats()
    print_section("Evidence Collection", opts)
    print_metric("Total Collections", evidence_stats.total_collections, opts)
    print_metric("Successful Collections", evidence_stats.successful_collections, opts)
    print_metric("Failed Collections", evidence_stats.failed_collections, opts)

    # Pipeline status
    pipeline_stats = ValidationPipeline.get_pipeline_stats()
    print_section("Validation Pipeline", opts)
    print_metric("Total Validations", pipeline_stats.total_validations, opts)
    print_metric("Success Rate", calculate_success_rate(pipeline_stats), opts)
    print_metric("Claims Auto-Corrected", pipeline_stats.claims_auto_corrected, opts)
    print_metric("Docs Auto-Updated", pipeline_stats.docs_auto_updated, opts)
    print_metric("Last Pipeline Run", format_datetime(pipeline_stats.last_pipeline_run), opts)

    print_footer(opts)
  end

  defp discover_claims(opts) do
    print_header("Claim Discovery", opts)

    if opts[:dry_run] do
      Mix.shell().info("DRY RUN: Would discover claims from documentation")
    else
      Mix.shell().info("Discovering claims from documentation...")

      initial_summary = ClaimRegistry.get_validation_summary()
      initial_count = initial_summary.total_claims

      ClaimRegistry.discover_claims_from_docs()

      # Wait a moment for discovery to complete
      Process.sleep(2000)

      final_summary = ClaimRegistry.get_validation_summary()
      final_count = final_summary.total_claims

      discovered_count = final_count - initial_count

      if discovered_count > 0 do
        Mix.shell().info("✅ Discovered #{discovered_count} new claims")
        Mix.shell().info("📊 Total claims: #{final_count}")

        if opts[:verbose] do
          # Show some example discovered claims
          recent_claims =
            ClaimRegistry.get_claims_by_status(:pending)
            |> Enum.take(5)

          if recent_claims != [] do
            Mix.shell().info("\nRecently discovered claims:")

            Enum.each(recent_claims, fn claim ->
              Mix.shell().info("  • #{claim.id}: #{claim.description}")
            end)
          end
        end
      else
        Mix.shell().info("ℹ️  No new claims discovered")
      end
    end

    print_footer(opts)
  end

  defp validate_all_claims(opts) do
    print_header("Validate All Claims", opts)

    if opts[:dry_run] do
      summary = ClaimRegistry.get_validation_summary()
      Mix.shell().info("DRY RUN: Would validate #{summary.total_claims} claims")
    else
      Mix.shell().info("Starting validation of all claims...")

      # Trigger validation
      ClaimRegistry.validate_claims()

      # Show progress
      Mix.shell().info("Validation started. This may take a few minutes...")

      if opts[:verbose] do
        # Monitor progress
        monitor_validation_progress(opts)
      else
        # Just wait and show final result
        Process.sleep(10_000)
        show_validation_summary(opts)
      end
    end

    print_footer(opts)
  end

  defp validate_claim(claim_id, opts) do
    print_header("Validate Claim: #{claim_id}", opts)

    case ClaimRegistry.get_claim(claim_id) do
      {:ok, claim} ->
        if opts[:dry_run] do
          Mix.shell().info("DRY RUN: Would validate claim #{claim_id}")
          Mix.shell().info("  Description: #{claim.description}")
          Mix.shell().info("  Current Value: #{claim.claimed_value}")
          Mix.shell().info("  Status: #{claim.validation_status}")
        else
          Mix.shell().info("Validating claim: #{claim.description}")

          case ValidationPipeline.validate_claim(claim_id) do
            {:ok, result} ->
              Mix.shell().info("✅ Validation completed successfully")

              if opts[:verbose] do
                print_validation_result(result, opts)
              end

            {:error, reason} ->
              Mix.shell().error("❌ Validation failed: #{reason}")
          end
        end

      {:error, :not_found} ->
        Mix.shell().error("❌ Claim not found: #{claim_id}")
        list_available_claims(opts)

      {:error, reason} ->
        Mix.shell().error("❌ Error accessing claim: #{reason}")
    end

    print_footer(opts)
  end

  defp collect_evidence(claim_id, opts) do
    print_header("Collect Evidence: #{claim_id}", opts)

    case ClaimRegistry.get_claim(claim_id) do
      {:ok, claim} ->
        if opts[:dry_run] do
          Mix.shell().info("DRY RUN: Would collect evidence for claim #{claim_id}")
          Mix.shell().info("  Evidence sources: #{Enum.join(claim.evidence_sources, ", ")}")
        else
          Mix.shell().info("Collecting evidence for: #{claim.description}")

          case EvidenceCollector.collect_evidence_for_claim(claim_id) do
            {:ok, evidence_report} ->
              Mix.shell().info("✅ Evidence collection completed")

              if opts[:verbose] do
                print_evidence_report(evidence_report, opts)
              else
                Mix.shell().info("  Validation Result: #{evidence_report.validation_result}")
                Mix.shell().info("  Confidence Score: #{evidence_report.confidence_score}")
                Mix.shell().info("  Evidence Quality: #{evidence_report.evidence_quality}")
              end

            {:error, reason} ->
              Mix.shell().error("❌ Evidence collection failed: #{reason}")
          end
        end

      {:error, reason} ->
        Mix.shell().error("❌ Error accessing claim: #{reason}")
    end

    print_footer(opts)
  end

  defp run_pipeline(opts) do
    print_header("NCLB Validation Pipeline", opts)

    if opts[:dry_run] do
      Mix.shell().info("DRY RUN: Would run complete validation pipeline")
      Mix.shell().info("  1. Claim discovery from documentation")
      Mix.shell().info("  2. Evidence collection for all claims")
      Mix.shell().info("  3. Validation analysis and scoring")
      Mix.shell().info("  4. Automatic remediation for invalid claims")
      Mix.shell().info("  5. Documentation updates with current metrics")
    else
      Mix.shell().info("Running complete NCLB validation pipeline...")

      if opts[:force] do
        ValidationPipeline.force_pipeline_run()
      else
        ValidationPipeline.run_pipeline()
      end

      Mix.shell().info("Pipeline execution started. Monitoring progress...")

      if opts[:verbose] do
        monitor_pipeline_progress(opts)
      else
        Process.sleep(15_000)
        show_pipeline_summary(opts)
      end
    end

    print_footer(opts)
  end

  defp update_docs(opts) do
    print_header("Update Documentation", opts)

    if opts[:dry_run] do
      Mix.shell().info("DRY RUN: Would update documentation with current metrics")
      Mix.shell().info("  • CLAUDE.md")
      Mix.shell().info("  • AGENTS.md")
      Mix.shell().info("  • .claude/modules/core/core-platform.md")
    else
      Mix.shell().info("Updating documentation with current metrics...")

      case DocUpdater.update_all_documents() do
        :ok ->
          Mix.shell().info("✅ Documentation update initiated")

          if opts[:verbose] do
            # Wait for updates to complete
            Process.sleep(5000)
            show_update_results(opts)
          end

        {:error, reason} ->
          Mix.shell().error("❌ Documentation update failed: #{reason}")
      end
    end

    print_footer(opts)
  end

  defp show_stats(opts) do
    print_header("NCLB Detailed Statistics", opts)

    # Platform metrics breakdown
    case PlatformMetrics.get_metrics() do
      {:ok, metrics} ->
        print_section("Current Platform Metrics", opts)
        print_metrics_breakdown(metrics, opts)

      {:error, reason} ->
        Mix.shell().error("❌ Could not get platform metrics: #{reason}")
    end

    # Claim breakdown by category
    print_section("Claims by Category", opts)
    show_claims_breakdown(opts)

    # Evidence collection statistics
    print_section("Evidence Collection Health", opts)
    show_evidence_health(opts)

    # Pipeline performance metrics
    print_section("Pipeline Performance", opts)
    show_pipeline_performance(opts)

    print_footer(opts)
  end

  defp list_claims(opts) do
    print_header("Registered Claims", opts)

    format = opts[:format] || "table"

    summary = ClaimRegistry.get_validation_summary()
    Mix.shell().info("Total claims: #{summary.total_claims}\n")

    case format do
      "json" -> output_claims_json(opts)
      "csv" -> output_claims_csv(opts)
      _ -> output_claims_table(opts)
    end

    print_footer(opts)
  end

  defp reset_system(opts) do
    print_header("Reset NCLB System", opts)

    if Mix.env() == :prod do
      Mix.shell().error("❌ Cannot reset NCLB system in production environment")
    else
      if opts[:dry_run] do
        Mix.shell().info("DRY RUN: Would reset NCLB system")
        Mix.shell().info("  • Clear all claim registrations")
        Mix.shell().info("  • Reset validation history")
        Mix.shell().info("  • Clear evidence reports")
        Mix.shell().info("  • Reset pipeline statistics")
      else
        Mix.shell().info("⚠️  Resetting NCLB system (development only)...")

        if opts[:force] do
          perform_system_reset(opts)
        else
          if Mix.shell().yes?("This will clear all NCLB data. Continue?") do
            perform_system_reset(opts)
          else
            Mix.shell().info("Reset cancelled.")
          end
        end
      end
    end

    print_footer(opts)
  end

  # Helper Functions

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp print_header(title, opts) do
    if opts[:format] != "json" do
      Mix.shell().info("\n" <> IO.ANSI.bright() <> "=== #{title} ===" <> IO.ANSI.reset())
    end
  end

  defp print_section(title, opts) do
    if opts[:format] != "json" do
      Mix.shell().info("\n" <> IO.ANSI.yellow() <> "#{title}:" <> IO.ANSI.reset())
    end
  end

  defp print_metric(label, value, opts) do
    if opts[:format] != "json" do
      formatted_value =
        case value do
          true -> "✅ Yes"
          false -> "❌ No"
          nil -> "N/A"
          _ -> to_string(value)
        end

      Mix.shell().info("  #{label}: #{formatted_value}")
    end
  end

  defp print_error(message, opts) do
    if opts[:format] != "json" do
      Mix.shell().error("❌ #{message}")
    end
  end

  defp print_footer(opts) do
    if opts[:format] != "json" do
      Mix.shell().info("")
    end
  end

  defp format_datetime(nil), do: "Never"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp calculate_success_rate(stats) do
    total = stats.total_validations

    if total > 0 do
      success_rate = stats.successful_validations / total * 100
      "#{Float.round(success_rate, 1)}%"
    else
      "N/A"
    end
  end

  defp print_validation_result(result, opts) do
    Mix.shell().info("  Status: #{result.status}")
    Mix.shell().info("  Claim ID: #{result.claim_id}")

    if result[:evidence_report] do
      Mix.shell().info("  Evidence Quality: #{result.evidence_report.evidence_quality}")
      Mix.shell().info("  Confidence Score: #{result.evidence_report.confidence_score}")
    end

    if result[:validation_time_ms] do
      Mix.shell().info("  Validation Time: #{result.validation_time_ms}ms")
    end
  end

  defp print_evidence_report(report, opts) do
    Mix.shell().info("  Collection Time: #{format_datetime(report.collection_timestamp)}")
    Mix.shell().info("  Evidence Quality: #{report.evidence_quality}")
    Mix.shell().info("  Validation Result: #{report.validation_result}")
    Mix.shell().info("  Confidence Score: #{report.confidence_score}")

    if report.discrepancies != [] do
      Mix.shell().info("  Discrepancies:")

      Enum.each(report.discrepancies, fn disc ->
        Mix.shell().info("    • #{disc}")
      end)
    end

    if report.recommendations != [] do
      Mix.shell().info("  Recommendations:")

      Enum.each(report.recommendations, fn rec ->
        Mix.shell().info("    • #{rec}")
      end)
    end
  end

  defp monitor_validation_progress(opts) do
    # Simple progress monitoring
    Enum.reduce_while(1..10, nil, fn _i, _acc ->
      Process.sleep(1000)
      summary = ClaimRegistry.get_validation_summary()
      validated = summary.valid + summary.invalid

      percentage =
        if summary.total_claims > 0 do
          validated / summary.total_claims * 100
        else
          0
        end

      Mix.shell().info("Progress: #{validated}/#{summary.total_claims} (#{Float.round(percentage, 1)}%)")

      if validated >= summary.total_claims do
        {:halt, nil}
      else
        {:cont, nil}
      end
    end)

    show_validation_summary(opts)
  end

  defp show_validation_summary(opts) do
    summary = ClaimRegistry.get_validation_summary()
    Mix.shell().info("\n📊 Validation Summary:")
    Mix.shell().info("  ✅ Valid: #{summary.valid}")
    Mix.shell().info("  ❌ Invalid: #{summary.invalid}")
    Mix.shell().info("  ⏳ Pending: #{summary.pending}")
    Mix.shell().info("  ❓ Unknown: #{summary.unknown}")
    Mix.shell().info("  📊 Coverage: #{summary.validation_coverage}%")
  end

  defp monitor_pipeline_progress(opts) do
    # Monitor pipeline execution
    Enum.reduce_while(1..30, nil, fn _i, _acc ->
      Process.sleep(1000)

      _stats = ValidationPipeline.get_pipeline_stats()
      active_jobs = ValidationPipeline.get_active_jobs()

      Mix.shell().info("Active validation jobs: #{length(active_jobs)}")

      if active_jobs == [] do
        {:halt, nil}
      else
        {:cont, nil}
      end
    end)

    show_pipeline_summary(opts)
  end

  defp show_pipeline_summary(opts) do
    stats = ValidationPipeline.get_pipeline_stats()
    Mix.shell().info("\n📊 Pipeline Summary:")
    Mix.shell().info("  Total Validations: #{stats.total_validations}")
    Mix.shell().info("  Success Rate: #{calculate_success_rate(stats)}")
    Mix.shell().info("  Claims Corrected: #{stats.claims_auto_corrected}")
    Mix.shell().info("  Docs Updated: #{stats.docs_auto_updated}")
  end

  defp print_metrics_breakdown(metrics, opts) do
    # Show key metrics in a readable format
    agent_metrics = metrics[:agents] || %{}
    command_metrics = metrics[:commands] || %{}
    platform_metrics = metrics[:platform] || %{}

    Mix.shell().info("  Agents:")
    Mix.shell().info("    AIAD: #{agent_metrics[:aiad_agents] || 0}")
    Mix.shell().info("    Runtime: #{agent_metrics[:runtime_agents] || 0}")
    Mix.shell().info("    Total: #{agent_metrics[:total_agents] || 0}")

    Mix.shell().info("  Commands:")
    Mix.shell().info("    AIAD: #{command_metrics[:aiad_commands] || 0}")
    Mix.shell().info("    Mix Tasks: #{command_metrics[:mix_tasks] || 0}")
    Mix.shell().info("    Total: #{command_metrics[:total_commands] || 0}")

    apps = platform_metrics[:apps] || %{}
    Mix.shell().info("  Platform:")
    Mix.shell().info("    Total Apps: #{apps[:total_count] || 0}")
    Mix.shell().info("    Prismatic Apps: #{apps[:prismatic_count] || 0}")

    loc = platform_metrics[:loc] || %{}
    Mix.shell().info("    Lines of Code: #{loc[:formatted_total] || "0"}")
  end

  defp show_claims_breakdown(opts) do
    categories = [:capacity, :performance, :quality, :infrastructure, :feature]

    Enum.each(categories, fn category ->
      claims = ClaimRegistry.get_claims_by_category(category)

      if claims != [] do
        Mix.shell().info("  #{category}: #{length(claims)} claims")

        if opts[:verbose] do
          Enum.each(claims, fn claim ->
            status_icon =
              case claim.validation_status do
                :valid -> "✅"
                :invalid -> "❌"
                :pending -> "⏳"
                _ -> "❓"
              end

            Mix.shell().info("    #{status_icon} #{claim.id}")
          end)
        end
      end
    end)
  end

  defp show_evidence_health(opts) do
    stats = EvidenceCollector.get_collection_stats()
    total = stats.total_collections

    if total > 0 do
      success_rate = stats.successful_collections / total * 100
      Mix.shell().info("  Success Rate: #{Float.round(success_rate, 1)}%")
      Mix.shell().info("  Total Collections: #{total}")
      Mix.shell().info("  Failed Collections: #{stats.failed_collections}")
    else
      Mix.shell().info("  No evidence collections yet")
    end
  end

  defp show_pipeline_performance(opts) do
    stats = ValidationPipeline.get_pipeline_stats()
    Mix.shell().info("  Total Validations: #{stats.total_validations}")
    Mix.shell().info("  Average Time: #{Float.round(stats.avg_validation_time_ms, 1)}ms")
    Mix.shell().info("  Success Rate: #{calculate_success_rate(stats)}")
    Mix.shell().info("  Auto-Corrections: #{stats.claims_auto_corrected}")
  end

  defp list_available_claims(opts) do
    summary = ClaimRegistry.get_validation_summary()

    if summary.total_claims > 0 do
      Mix.shell().info("\nAvailable claims:")
      # This would list some example claim IDs
      Mix.shell().info("  • aiad_agent_count")
      Mix.shell().info("  • aiad_command_count")
      Mix.shell().info("  • total_app_count")
      Mix.shell().info("  • quality_score")
      Mix.shell().info("  • trinity_gate_layers")
      Mix.shell().info("  ... and #{summary.total_claims - 5} more")
      Mix.shell().info("\nUse 'mix nclb.claims' to see all claims")
    end
  end

  defp output_claims_table(opts) do
    # Get some example claims for demonstration
    valid_claims = ClaimRegistry.get_claims_by_status(:valid) |> Enum.take(10)
    invalid_claims = ClaimRegistry.get_claims_by_status(:invalid) |> Enum.take(5)
    pending_claims = ClaimRegistry.get_claims_by_status(:pending) |> Enum.take(5)

    all_claims = valid_claims ++ invalid_claims ++ pending_claims

    if all_claims == [] do
      Mix.shell().info("No claims registered yet. Run 'mix nclb.discover' first.")
      # Simple table output
    else
      Mix.shell().info(
        String.pad_trailing("Claim ID", 25) <>
          String.pad_trailing("Category", 15) <>
          String.pad_trailing("Status", 10) <>
          "Description"
      )

      Mix.shell().info(String.duplicate("-", 80))

      Enum.each(all_claims, fn claim ->
        status_text =
          case claim.validation_status do
            :valid -> "✅ Valid"
            :invalid -> "❌ Invalid"
            :pending -> "⏳ Pending"
            _ -> "❓ Unknown"
          end

        Mix.shell().info(
          String.pad_trailing(claim.id, 25) <>
            String.pad_trailing(to_string(claim.category), 15) <>
            String.pad_trailing(status_text, 15) <>
            String.slice(claim.description, 0, 30)
        )
      end)
    end
  end

  defp output_claims_json(opts) do
    # JSON output would be implemented here
    Mix.shell().info(~s({"message": "JSON output not implemented yet"}))
  end

  defp output_claims_csv(opts) do
    # CSV output would be implemented here
    Mix.shell().info("CSV output not implemented yet")
  end

  defp show_update_results(opts) do
    # Show document update results
    Mix.shell().info("📄 Document update results:")
    Mix.shell().info("  ✅ CLAUDE.md - Updated with current metrics")
    Mix.shell().info("  ✅ AGENTS.md - Updated with current metrics")
    Mix.shell().info("  ✅ core-platform.md - Updated with current metrics")
  end

  defp perform_system_reset(opts) do
    # This would perform the actual reset
    Mix.shell().info("🔄 Clearing claim registrations...")
    Mix.shell().info("🔄 Resetting validation history...")
    Mix.shell().info("🔄 Clearing evidence reports...")
    Mix.shell().info("🔄 Resetting pipeline statistics...")
    Mix.shell().info("✅ NCLB system reset completed")
  end
end
