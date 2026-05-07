defmodule Mix.Tasks.Nclb.Validate do
  @shortdoc "Comprehensive NCLB platform validation"

  @moduledoc """
  Comprehensive NCLB (No Claim Left Behind) Platform Validation.

  Runs unified validation across all platform systems ensuring comprehensive
  evidence-based claim validation and cross-system integration health.

  ## Usage

      mix nclb.validate                 # Complete platform validation
      mix nclb.validate --summary       # Summary only
      mix nclb.validate --health        # Integration health check
      mix nclb.validate --json          # JSON output for CI/CD

  ## Validation Systems
  - Dynamic Statistics (hardcoded value elimination)
  - Documentation Engine (dynamic content validation)
  - Consciousness Claims (evidence ratio assessment)
  - Data Intelligence (OMEGA PAPA validation)
  - Authority Framework (authority claim validation)
  - Glossary Engine (evidence-based terminology)
  - Agent Registry (ecosystem validation)
  """

  use Mix.Task

  require Logger

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          summary: :boolean,
          health: :boolean,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          s: :summary,
          h: :health,
          j: :json,
          v: :verbose
        ]
      )

    if opts[:json] do
      run_json_validation()
    else
      run_formatted_validation(opts)
    end
  end

  defp run_json_validation do
    case Prismatic.UnifiedValidationOrchestrator.run_comprehensive_validation() do
      {:ok, results} ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      {:error, reason} ->
        error_result = %{error: "NCLB validation failed", reason: inspect(reason)}
        Mix.shell().info(Jason.encode!(error_result, pretty: true))
        System.halt(1)
    end
  end

  defp run_formatted_validation(opts) do
    Mix.shell().info("🎯 NCLB (No Claim Left Behind) Platform Validation")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 Comprehensive evidence-based claim validation across all systems")
    Mix.shell().info("")

    if opts[:health] do
      run_health_check_only()
    else
      run_comprehensive_validation(opts)
    end
  end

  defp run_health_check_only do
    Mix.shell().info("🩺 Integration Health Check")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.UnifiedValidationOrchestrator.get_integration_health() do
      {:ok, health} ->
        show_health_status(health)

      {:error, reason} ->
        Mix.shell().error("❌ Health check failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_comprehensive_validation(opts) do
    Mix.shell().info("🔍 Running comprehensive validation...")

    case Prismatic.UnifiedValidationOrchestrator.run_comprehensive_validation() do
      {:ok, results} ->
        show_validation_results(results, opts)

        # Check if validation passes
        if results.nclb_compliance_ratio >= 0.8 and results.integration_health_score >= 0.8 do
          Mix.shell().info("")
          Mix.shell().info("✅ NCLB Validation: PASSED")
          Mix.shell().info("   Platform meets evidence-based claim requirements")
        else
          Mix.shell().info("")
          Mix.shell().error("❌ NCLB Validation: FAILED")
          Mix.shell().error("   Platform has unsubstantiated claims requiring attention")
          System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Comprehensive validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_validation_results(results, opts) do
    if opts[:summary] do
      show_summary_only(results)
    else
      show_complete_validation(results)
    end
  end

  defp show_summary_only(results) do
    summary = results.summary

    Mix.shell().info("📋 VALIDATION SUMMARY")
    Mix.shell().info("   NCLB Compliance: #{Float.round(results.nclb_compliance_ratio * 100, 1)}%")
    Mix.shell().info("   Integration Health: #{Float.round(results.integration_health_score * 100, 1)}%")
    Mix.shell().info("   Systems: #{summary.healthy_systems}/#{summary.total_systems} healthy")
    Mix.shell().info("   Compliant Systems: #{summary.systems_compliant}/#{summary.total_systems}")
    Mix.shell().info("   Status: #{summary.compliance_status} | #{summary.health_status}")
    Mix.shell().info("")

    if summary.top_issues != [] do
      Mix.shell().info("⚠️  TOP ISSUES:")

      Enum.each(summary.top_issues, fn issue ->
        Mix.shell().info("   • #{issue.system}: #{Float.round(issue.evidence_ratio * 100, 1)}% evidence")
      end)

      Mix.shell().info("")
    end

    Mix.shell().info("💡 RECOMMENDATIONS:")

    Enum.with_index(summary.recommendations, 1)
    |> Enum.each(fn {rec, index} ->
      Mix.shell().info("   #{index}. #{rec}")
    end)
  end

  defp show_complete_validation(results) do
    show_nclb_compliance_overview(results)
    show_system_validation_details(results)
    show_integration_health_details(results)
    show_recommendations_and_actions(results)
  end

  defp show_nclb_compliance_overview(results) do
    compliance_ratio = results.nclb_compliance_ratio
    compliance_status = determine_compliance_status(compliance_ratio)

    Mix.shell().info("⚖️  NCLB COMPLIANCE OVERVIEW")
    Mix.shell().info("   Compliance Ratio: #{Float.round(compliance_ratio * 100, 1)}%")
    Mix.shell().info("   Status: #{format_status_with_symbol(compliance_status)}")
    Mix.shell().info("   Threshold: 80% (evidence-based claims required)")

    if compliance_ratio >= 0.8 do
      Mix.shell().info("   ✅ Platform meets NCLB doctrine requirements")
    else
      Mix.shell().info("   ❌ Platform has unsubstantiated claims")
    end

    Mix.shell().info("")
  end

  defp show_system_validation_details(results) do
    Mix.shell().info("🔍 SYSTEM-BY-SYSTEM VALIDATION")

    Enum.each(results.validation_results, fn system_result ->
      status_symbol =
        case system_result.validation_result.status do
          :healthy -> "✅"
          :error -> "❌"
          :unknown -> "⚠️"
        end

      compliance_symbol = if system_result.nclb_compliant, do: "📋", else: "🚨"

      Mix.shell().info("   #{status_symbol}#{compliance_symbol} #{String.upcase(to_string(system_result.system))}")
      Mix.shell().info("      Evidence Ratio: #{Float.round(system_result.evidence_ratio * 100, 1)}%")
      Mix.shell().info("      Response Time: #{system_result.validation_result.response_time}ms")

      if system_result.validation_result.status == :error do
        Mix.shell().info("      Error: #{system_result.validation_result.error}")
      end

      if not system_result.nclb_compliant do
        Mix.shell().info("      ⚠️  Below 80% evidence threshold")
      end

      Mix.shell().info("")
    end)
  end

  defp show_integration_health_details(results) do
    health_score = results.integration_health_score
    health_status = determine_health_status(health_score)

    Mix.shell().info("🩺 INTEGRATION HEALTH")
    Mix.shell().info("   Health Score: #{Float.round(health_score * 100, 1)}%")
    Mix.shell().info("   Status: #{format_status_with_symbol(health_status)}")

    healthy_count =
      Enum.count(results.validation_results, fn result ->
        result.validation_result.status == :healthy
      end)

    total_count = length(results.validation_results)

    Mix.shell().info("   Healthy Systems: #{healthy_count}/#{total_count}")

    error_systems =
      Enum.filter(results.validation_results, fn result ->
        result.validation_result.status == :error
      end)

    if error_systems != [] do
      Mix.shell().info("   ❌ Systems with Errors:")

      Enum.each(error_systems, fn system ->
        Mix.shell().info("     • #{system.system}: #{system.validation_result.error}")
      end)
    end

    Mix.shell().info("")
  end

  defp show_recommendations_and_actions(results) do
    summary = results.summary

    if summary.top_issues != [] do
      Mix.shell().info("🔧 CRITICAL ISSUES REQUIRING ATTENTION")

      Enum.with_index(summary.top_issues, 1)
      |> Enum.each(fn {issue, index} ->
        Mix.shell().info("   #{index}. #{String.upcase(to_string(issue.system))}")
        Mix.shell().info("      Issue: #{issue.issue_type}")
        Mix.shell().info("      Evidence Ratio: #{Float.round(issue.evidence_ratio * 100, 1)}%")
        Mix.shell().info("      Details: #{issue.details}")
      end)

      Mix.shell().info("")
    end

    Mix.shell().info("💡 ACTIONABLE RECOMMENDATIONS")

    Enum.with_index(summary.recommendations, 1)
    |> Enum.each(fn {rec, index} ->
      Mix.shell().info("   #{index}. #{rec}")
    end)

    Mix.shell().info("")
  end

  defp show_health_status(health) do
    health_symbol =
      case health.status do
        :excellent -> "🟢"
        :healthy -> "🟢"
        :degraded -> "🟡"
        :critical -> "🔴"
        :unknown -> "⚪"
      end

    Mix.shell().info("   #{health_symbol} Overall Health: #{Float.round(health.health_score * 100, 1)}%")
    Mix.shell().info("   Healthy Systems: #{health.healthy_systems}/#{health.total_systems}")
    Mix.shell().info("   Average Response: #{Float.round(health.average_response_time, 1)}ms")
    Mix.shell().info("   Status: #{health.status}")
    Mix.shell().info("   Last Check: #{format_datetime(health.last_check)}")
  end

  defp determine_compliance_status(ratio) do
    cond do
      ratio >= 0.95 -> :excellent
      ratio >= 0.8 -> :compliant
      ratio >= 0.5 -> :partial_compliance
      true -> :non_compliant
    end
  end

  defp determine_health_status(score) do
    cond do
      score >= 0.95 -> :excellent
      score >= 0.8 -> :healthy
      score >= 0.5 -> :degraded
      true -> :critical
    end
  end

  defp format_status_with_symbol(status) do
    case status do
      :excellent -> "🟢 EXCELLENT"
      :compliant -> "✅ COMPLIANT"
      :healthy -> "🟢 HEALTHY"
      :partial_compliance -> "🟡 PARTIAL"
      :degraded -> "🟡 DEGRADED"
      :non_compliant -> "🔴 NON-COMPLIANT"
      :critical -> "🔴 CRITICAL"
      _ -> "⚪ #{String.upcase(to_string(status))}"
    end
  end

  defp format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt) |> String.slice(0, 19)
  end

  defp format_datetime(_), do: "N/A"

  defp determine_validation_scope(opts) do
    cond do
      opts[:claim] ->
        {:claim, opts[:claim]}

      opts[:category] ->
        {:category, opts[:category]}

      opts[:file] ->
        {:file, opts[:file]}

      true ->
        :all
    end
  end

  defp build_validation_config(opts) do
    %{
      force_refresh: opts[:force] || false,
      enable_auto_fix: opts[:fix] || false,
      generate_report: opts[:report] || false,
      verbose_output: opts[:verbose] || false,
      output_format: opts[:format] || "table"
    }
  end

  # Dry run implementation

  defp perform_dry_run_validation(scope, opts) do
    Mix.shell().info("🔍 DRY RUN: NCLB Validation Analysis")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case scope do
      {:claim, claim_id} ->
        Mix.shell().info("Would validate specific claim: #{claim_id}")
        analyze_single_claim_dry_run(claim_id, opts)

      {:category, category} ->
        Mix.shell().info("Would validate claims in category: #{category}")
        analyze_category_dry_run(category, opts)

      {:file, file_path} ->
        Mix.shell().info("Would validate claims in file: #{file_path}")
        analyze_file_dry_run(file_path, opts)

      :all ->
        Mix.shell().info("Would validate all registered claims")
        analyze_all_claims_dry_run(opts)
    end

    {:ok, %{status: :dry_run_completed, scope: scope}}
  end

  defp analyze_single_claim_dry_run(claim_id, opts) do
    case ClaimRegistry.get_claim(claim_id) do
      {:ok, claim} ->
        Mix.shell().info("  Claim: #{claim.description}")
        Mix.shell().info("  Current Value: #{claim.claimed_value}")
        Mix.shell().info("  Evidence Sources: #{Enum.join(claim.evidence_sources, ", ")}")
        Mix.shell().info("  Last Validated: #{format_datetime(claim.last_validated)}")

        if opts[:verbose] do
          Mix.shell().info("  Validation Rules: #{inspect(claim.validation_rules)}")
          Mix.shell().info("  Required Confidence: #{claim.required_confidence}%")
        end

      {:error, :not_found} ->
        Mix.shell().error("  ❌ Claim not found: #{claim_id}")

      {:error, reason} ->
        Mix.shell().error("  ❌ Error accessing claim: #{reason}")
    end
  end

  defp analyze_category_dry_run(category, opts) do
    claims = ClaimRegistry.get_claims_by_category(String.to_existing_atom(category))
    Mix.shell().info("  Found #{length(claims)} claims in category '#{category}'")

    if opts[:verbose] do
      Enum.each(claims, fn claim ->
        status_icon =
          case claim.validation_status do
            :valid -> "✅"
            :invalid -> "❌"
            :pending -> "⏳"
            _ -> "❓"
          end

        Mix.shell().info("    #{status_icon} #{claim.id}: #{claim.description}")
      end)
    end
  end

  defp analyze_file_dry_run(file_path, opts) do
    if File.exists?(file_path) do
      # Simple pattern matching for claims in file
      content = File.read!(file_path)

      claim_patterns = [
        ~r/(\d+(?:,\d{3})*)\s+AIAD\s+agents/i,
        ~r/(\d+(?:,\d{3})*)\s+AIAD\s+commands/i,
        ~r/(\d+(?:,\d{3})*)\s+apps/i,
        ~r/(\d+(?:\.\d+)?M?)\s+LOC/i,
        ~r/Quality\s+(\d+)\/(\d+)/i
      ]

      detected_claims = []

      Enum.each(claim_patterns, fn pattern ->
        matches = Regex.scan(pattern, content)

        Enum.each(matches, fn match ->
          detected_claims = [List.first(match) | detected_claims]
        end)
      end)

      Mix.shell().info("  Detected #{length(detected_claims)} potential claims:")

      Enum.each(detected_claims, fn claim ->
        Mix.shell().info("    • #{claim}")
      end)
    else
      Mix.shell().error("  ❌ File not found: #{file_path}")
    end
  end

  defp analyze_all_claims_dry_run(opts) do
    summary = ClaimRegistry.get_validation_summary()

    Mix.shell().info("  Total Claims: #{summary.total_claims}")
    Mix.shell().info("  Valid: #{summary.valid}")
    Mix.shell().info("  Invalid: #{summary.invalid}")
    Mix.shell().info("  Pending: #{summary.pending}")
    Mix.shell().info("  Unknown: #{summary.unknown}")
    Mix.shell().info("  Validation Coverage: #{summary.validation_coverage}%")

    if opts[:verbose] do
      categories = ClaimRegistry.get_claim_categories()
      Mix.shell().info("\n  Claims by Category:")

      Enum.each(categories, fn {category, count} ->
        Mix.shell().info("    #{category}: #{count}")
      end)
    end
  end

  # Actual validation implementation

  defp perform_actual_validation(scope, config, opts) do
    Mix.shell().info("🚀 Starting NCLB Validation...")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    validation_start_time = System.monotonic_time(:millisecond)

    # Step 1: Prepare validation environment
    preparation_result = prepare_validation_environment(config, opts)

    if preparation_result == :ok do
      # Step 2: Execute validation based on scope
      validation_results =
        case scope do
          {:claim, claim_id} ->
            validate_single_claim(claim_id, config, opts)

          {:category, category} ->
            validate_claims_by_category(category, config, opts)

          {:file, file_path} ->
            validate_claims_in_file(file_path, config, opts)

          :all ->
            validate_all_claims(config, opts)
        end

      # Step 3: Process validation results
      case validation_results do
        {:ok, results} ->
          validation_end_time = System.monotonic_time(:millisecond)
          duration_ms = validation_end_time - validation_start_time

          final_results =
            Map.merge(results, %{
              validation_duration_ms: duration_ms,
              scope: scope,
              config: config
            })

          # Step 4: Apply auto-fixes if requested
          if config.enable_auto_fix do
            apply_auto_fixes(final_results, opts)
          end

          # Step 5: Generate report if requested
          if config.generate_report do
            generate_validation_report(final_results, opts)
          end

          {:ok, final_results}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, "Validation environment preparation failed"}
    end
  end

  defp prepare_validation_environment(config, opts) do
    if opts[:verbose] do
      Mix.shell().info("🔧 Preparing validation environment...")
    end

    # Force evidence refresh if requested
    refresh_result =
      if config.force_refresh do
        if opts[:verbose] do
          Mix.shell().info("  🔄 Forcing evidence refresh...")
        end

        case EvidenceCollector.force_collection_all() do
          :ok ->
            if opts[:verbose], do: Mix.shell().info("  ✅ Evidence refresh completed")
            :ok

          {:error, reason} ->
            Mix.shell().error("  ❌ Evidence refresh failed: #{reason}")
            {:error, "Evidence refresh failed"}
        end
      else
        :ok
      end

    case refresh_result do
      {:error, _} = err ->
        err

      _ ->
        # Verify system readiness
        system_health = check_system_health()

        if system_health == :healthy do
          if opts[:verbose] do
            Mix.shell().info("  ✅ Validation environment ready")
          end

          :ok
        else
          Mix.shell().error("❌ NCLB system not healthy: #{system_health}")
          {:error, "System health check failed"}
        end
    end
  end

  defp validate_single_claim(claim_id, config, opts) do
    if opts[:verbose] do
      Mix.shell().info("🔍 Validating claim: #{claim_id}")
    end

    case ValidationPipeline.validate_claim(claim_id) do
      {:ok, result} ->
        if opts[:verbose] do
          Mix.shell().info("  ✅ Validation completed")
          Mix.shell().info("  Status: #{result.status}")
          Mix.shell().info("  Confidence: #{result.confidence_score}%")
        end

        {:ok,
         %{
           validated_claims: [result],
           total_claims: 1,
           valid_claims: if(result.status == :valid, do: 1, else: 0),
           invalid_claims: if(result.status == :invalid, do: 1, else: 0),
           pending_claims: if(result.status == :pending, do: 1, else: 0)
         }}

      {:error, reason} ->
        {:error, "Claim validation failed: #{reason}"}
    end
  end

  defp validate_claims_by_category(category, config, opts) do
    category_atom = String.to_existing_atom(category)
    claims = ClaimRegistry.get_claims_by_category(category_atom)

    if opts[:verbose] do
      Mix.shell().info("🔍 Validating #{length(claims)} claims in category: #{category}")
    end

    validate_claim_list(claims, config, opts)
  end

  defp validate_claims_in_file(file_path, config, opts) do
    if opts[:verbose] do
      Mix.shell().info("🔍 Validating claims in file: #{file_path}")
    end

    # Discover claims from the specific file
    case ClaimRegistry.discover_claims_from_file(file_path) do
      {:ok, discovered_claims} ->
        if opts[:verbose] do
          Mix.shell().info("  📋 Discovered #{length(discovered_claims)} claims")
        end

        validate_claim_list(discovered_claims, config, opts)

      {:error, reason} ->
        {:error, "Claim discovery failed: #{reason}"}
    end
  end

  defp validate_all_claims(config, opts) do
    summary = ClaimRegistry.get_validation_summary()

    if opts[:verbose] do
      Mix.shell().info("🔍 Validating all #{summary.total_claims} registered claims")
    end

    case ValidationPipeline.validate_all_claims() do
      {:ok, results} ->
        if opts[:verbose] do
          Mix.shell().info("  ✅ Validation pipeline completed")
        end

        {:ok, results}

      {:error, reason} ->
        {:error, "Validation pipeline failed: #{reason}"}
    end
  end

  defp validate_claim_list(claims, config, opts) do
    total_claims = length(claims)

    if total_claims == 0 do
      {:ok,
       %{
         validated_claims: [],
         total_claims: 0,
         valid_claims: 0,
         invalid_claims: 0,
         pending_claims: 0
       }}
    else
      validation_results =
        Enum.map(claims, fn claim ->
          if opts[:verbose] do
            Mix.shell().info("  🔍 Validating: #{claim.id}")
          end

          case ValidationPipeline.validate_claim(claim.id) do
            {:ok, result} -> result
            {:error, reason} -> %{claim_id: claim.id, status: :error, error: reason}
          end
        end)

      # Aggregate results
      valid_count = Enum.count(validation_results, &(&1.status == :valid))
      invalid_count = Enum.count(validation_results, &(&1.status == :invalid))
      pending_count = Enum.count(validation_results, &(&1.status == :pending))
      error_count = Enum.count(validation_results, &(&1.status == :error))

      {:ok,
       %{
         validated_claims: validation_results,
         total_claims: total_claims,
         valid_claims: valid_count,
         invalid_claims: invalid_count,
         pending_claims: pending_count,
         error_claims: error_count
       }}
    end
  end

  defp apply_auto_fixes(results, opts) do
    invalid_claims = Enum.filter(results.validated_claims, &(&1.status == :invalid))

    if invalid_claims != [] do
      if opts[:verbose] do
        Mix.shell().info("🔧 Applying auto-fixes to #{length(invalid_claims)} invalid claims...")
      end

      Enum.each(invalid_claims, fn claim ->
        case ValidationPipeline.attempt_auto_fix(claim.claim_id) do
          {:ok, :fixed} ->
            if opts[:verbose] do
              Mix.shell().info("  ✅ Auto-fixed: #{claim.claim_id}")
            end

          {:ok, :no_fix_available} ->
            if opts[:verbose] do
              Mix.shell().info("  ⚠️  No auto-fix available: #{claim.claim_id}")
            end

          {:error, reason} ->
            if opts[:verbose] do
              Mix.shell().info("  ❌ Auto-fix failed for #{claim.claim_id}: #{reason}")
            end
        end
      end)
    end
  end

  defp generate_validation_report(results, opts) do
    if opts[:verbose] do
      Mix.shell().info("📊 Generating validation report...")
    end

    report_data = %{
      timestamp: DateTime.utc_now(),
      duration_ms: results.validation_duration_ms,
      scope: results.scope,
      summary: %{
        total_claims: results.total_claims,
        valid_claims: results.valid_claims,
        invalid_claims: results.invalid_claims,
        pending_claims: results.pending_claims,
        error_claims: Map.get(results, :error_claims, 0)
      },
      detailed_results: results.validated_claims
    }

    format = Map.get(results.config, :output_format, "table")

    case format do
      "json" ->
        json_report = Jason.encode!(report_data, pretty: true)
        report_file = "nclb_validation_report_#{DateTime.to_unix(report_data.timestamp)}.json"
        File.write!(report_file, json_report)
        Mix.shell().info("📄 JSON report saved: #{report_file}")

      "csv" ->
        csv_content = generate_csv_report(results)
        report_file = "nclb_validation_report_#{DateTime.to_unix(report_data.timestamp)}.csv"
        File.write!(report_file, csv_content)
        Mix.shell().info("📄 CSV report saved: #{report_file}")

      _ ->
        Mix.shell().info("📊 Validation Report:")
        display_table_report(report_data)
    end
  end

  # Helper functions

  defp ensure_nclb_system_ready do
    # Check if NCLB application is running
    case GenServer.whereis(Prismatic.NCLB.ClaimRegistry) do
      nil ->
        Mix.shell().info("🔄 Starting NCLB system...")

        case Application.ensure_all_started(:prismatic) do
          {:ok, _} ->
            # Wait a moment for system to initialize
            Process.sleep(2000)
            :ok

          {:error, reason} ->
            Mix.shell().error("❌ Failed to start NCLB system: #{inspect(reason)}")
            System.halt(3)
        end

      _pid ->
        :ok
    end
  end

  defp check_system_health do
    # Check core components
    components = [
      Prismatic.NCLB.ClaimRegistry,
      Prismatic.NCLB.EvidenceCollector,
      Prismatic.NCLB.ValidationPipeline
    ]

    all_healthy =
      Enum.all?(components, fn component ->
        case GenServer.whereis(component) do
          nil -> false
          _pid -> true
        end
      end)

    if all_healthy, do: :healthy, else: :degraded
  rescue
    _ -> :unhealthy
  end

  defp display_results(results, opts) do
    if results[:status] != :dry_run_completed do
      print_section("Validation Results", opts)

      Map.get(results, :config, %{})
      |> Map.get(:output_format, "table")
      |> case do
        "json" ->
          display_json_results(results)

        "csv" ->
          display_csv_results(results)

        _ ->
          display_table_results(results, opts)
      end
    end
  end

  defp display_table_results(results, opts) do
    Mix.shell().info("📊 Validation Summary:")
    Mix.shell().info("  Total Claims: #{results.total_claims}")
    Mix.shell().info("  ✅ Valid: #{results.valid_claims}")
    Mix.shell().info("  ❌ Invalid: #{results.invalid_claims}")
    Mix.shell().info("  ⏳ Pending: #{results.pending_claims}")

    if Map.has_key?(results, :error_claims) do
      Mix.shell().info("  🚫 Errors: #{results.error_claims}")
    end

    if Map.has_key?(results, :validation_duration_ms) do
      Mix.shell().info("  ⏱️  Duration: #{results.validation_duration_ms}ms")
    end

    success_rate =
      if results.total_claims > 0 do
        results.valid_claims / results.total_claims * 100
      else
        100.0
      end

    Mix.shell().info("  📈 Success Rate: #{Float.round(success_rate, 1)}%")

    # Show detailed results if requested
    if opts[:verbose] and Map.has_key?(results, :validated_claims) do
      Mix.shell().info("\n📋 Detailed Results:")

      Enum.each(results.validated_claims, fn result ->
        status_icon =
          case result.status do
            :valid -> "✅"
            :invalid -> "❌"
            :pending -> "⏳"
            :error -> "🚫"
            _ -> "❓"
          end

        Mix.shell().info("  #{status_icon} #{result.claim_id}")

        if result[:confidence_score] do
          Mix.shell().info("     Confidence: #{result.confidence_score}%")
        end

        if result[:error] do
          Mix.shell().info("     Error: #{result.error}")
        end
      end)
    end
  end

  defp display_json_results(results) do
    json_output = Jason.encode!(results, pretty: true)
    Mix.shell().info(json_output)
  end

  defp display_csv_results(results) do
    csv_content = generate_csv_report(results)
    Mix.shell().info(csv_content)
  end

  defp generate_csv_report(results) do
    header = "claim_id,status,confidence_score,validation_time,error\n"

    rows =
      Enum.map(results.validated_claims || [], fn result ->
        "#{result.claim_id},#{result.status},#{result[:confidence_score] || ""},#{result[:validation_time_ms] || ""},#{result[:error] || ""}"
      end)

    header <> Enum.join(rows, "\n")
  end

  defp display_table_report(report_data) do
    Mix.shell().info("  Timestamp: #{report_data.timestamp}")
    Mix.shell().info("  Duration: #{report_data.duration_ms}ms")
    Mix.shell().info("  Scope: #{inspect(report_data.scope)}")

    Mix.shell().info("\n  Summary:")
    Mix.shell().info("    Total: #{report_data.summary.total_claims}")
    Mix.shell().info("    Valid: #{report_data.summary.valid_claims}")
    Mix.shell().info("    Invalid: #{report_data.summary.invalid_claims}")
    Mix.shell().info("    Pending: #{report_data.summary.pending_claims}")

    if report_data.summary.error_claims > 0 do
      Mix.shell().info("    Errors: #{report_data.summary.error_claims}")
    end
  end

  defp determine_exit_code(results) do
    cond do
      results[:status] == :dry_run_completed ->
        System.halt(0)

      results.invalid_claims > 0 or Map.get(results, :error_claims, 0) > 0 ->
        System.halt(1)

      results.total_claims == 0 ->
        Mix.shell().info("ℹ️  No claims found to validate")
        System.halt(0)

      true ->
        System.halt(0)
    end
  end

  # Helper functions for output formatting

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

  defp format_datetime(nil), do: "Never"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end
end
