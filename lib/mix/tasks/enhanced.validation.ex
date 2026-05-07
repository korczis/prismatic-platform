defmodule Mix.Tasks.Enhanced.Validation do
  @moduledoc """
  Enhanced Cross-System Validation.

  Provides comprehensive cross-system validation ensuring deep integration,
  consistency, and evidence-based operation across all platform systems.

  ## Usage

      mix enhanced.validation                # Complete cross-system validation
      mix enhanced.validation --system NAME # Validate specific system integration
      mix enhanced.validation --dependencies # System dependency validation
      mix enhanced.validation --evidence     # Evidence consistency validation
      mix enhanced.validation --healing      # Trigger healing actions
      mix enhanced.validation --json         # JSON output for automation

  ## Validation Components
  - Individual system health validation
  - Cross-system integration validation
  - System dependency health checking
  - Evidence consistency validation
  - Automated healing recommendations
  """

  use Mix.Task
  require Logger

  @shortdoc "Enhanced cross-system validation and healing"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, args, _invalid} = OptionParser.parse(args,
      switches: [
        system: :string,
        dependencies: :boolean,
        evidence: :boolean,
        healing: :boolean,
        json: :boolean,
        verbose: :boolean
      ],
      aliases: [
        s: :system,
        d: :dependencies,
        e: :evidence,
        h: :healing,
        j: :json,
        v: :verbose
      ]
    )

    if opts[:json] do
      run_json_validation(opts, args)
    else
      run_formatted_validation(opts, args)
    end
  end

  defp run_json_validation(opts, args) do
    case perform_validation_task(opts, args) do
      {:ok, results} ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      {:error, reason} ->
        error_result = %{error: "Enhanced validation failed", reason: inspect(reason)}
        Mix.shell().info(Jason.encode!(error_result, pretty: true))
        System.halt(1)
    end
  end

  defp run_formatted_validation(opts, args) do
    Mix.shell().info("🔧 ENHANCED CROSS-SYSTEM VALIDATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("⚡ Deep integration validation with automated healing")
    Mix.shell().info("")

    cond do
      opts[:system] ->
        run_system_validation(opts[:system])

      opts[:dependencies] ->
        run_dependency_validation()

      opts[:evidence] ->
        run_evidence_validation()

      opts[:healing] ->
        run_healing_actions()

      true ->
        run_comprehensive_validation(opts[:verbose])
    end
  end

  defp perform_validation_task(opts, args) do
    cond do
      opts[:system] ->
        system_atom = String.to_existing_atom(opts[:system])
        Prismatic.EnhancedCrossSystemValidator.validate_system_integration(system_atom)

      opts[:dependencies] ->
        Prismatic.EnhancedCrossSystemValidator.get_system_dependencies()

      opts[:evidence] ->
        # Run comprehensive validation and extract evidence validation
        case Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation() do
          {:ok, results} -> {:ok, results.evidence_validations}
          error -> error
        end

      opts[:healing] and length(args) >= 2 ->
        [system_str, issue_type_str] = Enum.take(args, 2)
        system_atom = String.to_existing_atom(system_str)
        issue_type_atom = String.to_existing_atom(issue_type_str)
        Prismatic.EnhancedCrossSystemValidator.trigger_healing(system_atom, issue_type_atom)

      true ->
        Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation()
    end
  end

  defp run_system_validation(system_name) do
    Mix.shell().info("🔍 System Integration Validation: #{system_name}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    system_atom = String.to_existing_atom(system_name)

    case Prismatic.EnhancedCrossSystemValidator.validate_system_integration(system_atom) do
      {:ok, validation_result} ->
        show_system_validation_result(validation_result)

      {:error, reason} ->
        Mix.shell().error("❌ System validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_dependency_validation do
    Mix.shell().info("🔗 System Dependency Validation")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.EnhancedCrossSystemValidator.get_system_dependencies() do
      {:ok, dependencies} ->
        show_dependency_validation_result(dependencies)

      {:error, reason} ->
        Mix.shell().error("❌ Dependency validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_evidence_validation do
    Mix.shell().info("📊 Evidence Consistency Validation")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation() do
      {:ok, results} ->
        show_evidence_validation_result(results.evidence_validations)

      {:error, reason} ->
        Mix.shell().error("❌ Evidence validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_healing_actions do
    Mix.shell().info("🏥 System Healing Actions")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    Mix.shell().info("Usage: mix enhanced.validation --healing SYSTEM ISSUE_TYPE")
    Mix.shell().info("")
    Mix.shell().info("Available systems:")
    Mix.shell().info("  • dynamic_statistics_engine")
    Mix.shell().info("  • unified_validation_orchestrator")
    Mix.shell().info("  • authority_framework")
    Mix.shell().info("  • consciousness_validator")
    Mix.shell().info("  • documentation_engine")
    Mix.shell().info("  • glossary_engine")
    Mix.shell().info("  • data_intelligence_validator")
    Mix.shell().info("")
    Mix.shell().info("Available issue types:")
    Mix.shell().info("  • system_not_running")
    Mix.shell().info("  • health_check_failed")
    Mix.shell().info("  • integration_failure")
    Mix.shell().info("  • evidence_inconsistency")
  end

  defp run_comprehensive_validation(verbose) do
    Mix.shell().info("🔍 Running comprehensive cross-system validation...")
    Mix.shell().info("")

    case Prismatic.EnhancedCrossSystemValidator.run_comprehensive_validation() do
      {:ok, validation_results} ->
        show_comprehensive_validation_results(validation_results, verbose)

        # Check overall health and exit code
        if validation_results.overall_health.status == :critical do
          Mix.shell().error("")
          Mix.shell().error("❌ CRITICAL ISSUES DETECTED - Platform requires immediate attention")
          System.halt(1)
        elsif validation_results.overall_health.status == :warning do
          Mix.shell().info("")
          Mix.shell().info("⚠️  WARNING - Some systems require attention")
        else
          Mix.shell().info("")
          Mix.shell().info("✅ ALL SYSTEMS HEALTHY - Cross-system validation passed")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Comprehensive validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_system_validation_result(validation_result) do
    system_health = validation_result.system_health
    integration_score = validation_result.integration_score

    status_symbol = case system_health.status do
      :healthy -> "🟢"
      :warning -> "🟡"
      :critical -> "🔴"
      :unknown -> "⚪"
    end

    Mix.shell().info("   #{status_symbol} System: #{String.upcase(to_string(validation_result.system))}")
    Mix.shell().info("   Health Score: #{Float.round(system_health.health_score * 100, 1)}%")
    Mix.shell().info("   Integration Score: #{Float.round(integration_score * 100, 1)}%")

    if not Enum.empty?(system_health.issues) do
      Mix.shell().info("")
      Mix.shell().info("   ⚠️  SYSTEM ISSUES:")
      Enum.each(system_health.issues, fn issue ->
        Mix.shell().info("     • #{issue}")
      end)
    end

    if not Enum.empty?(validation_result.related_integrations) do
      Mix.shell().info("")
      Mix.shell().info("   🔗 RELATED INTEGRATIONS:")
      Enum.each(validation_result.related_integrations, fn integration ->
        integration_status = case integration.integration_result.status do
          :healthy -> "✅"
          :warning -> "⚠️"
          :critical -> "❌"
        end

        Mix.shell().info("     #{integration_status} #{integration.system_from} → #{integration.system_to}")
        Mix.shell().info("        Score: #{Float.round(integration.integration_result.integration_score * 100, 1)}%")
      end)
    end
  end

  defp show_dependency_validation_result(dependencies) do
    Mix.shell().info("   Total Systems: #{dependencies.total_systems}")
    Mix.shell().info("   Total Dependencies: #{dependencies.dependency_count}")
    Mix.shell().info("")

    Mix.shell().info("   🔗 DEPENDENCY MAP:")
    Enum.each(dependencies.dependency_map, fn {system, deps} ->
      Mix.shell().info("     #{String.upcase(to_string(system))} depends on:")
      Enum.each(deps, fn dep ->
        Mix.shell().info("       • #{String.upcase(to_string(dep))}")
      end)
      Mix.shell().info("")
    end)
  end

  defp show_evidence_validation_result(evidence_validations) do
    Mix.shell().info("   Total Evidence Sources: #{evidence_validations.total_evidence_sources}")
    Mix.shell().info("   Consistent Sources: #{evidence_validations.consistent_sources}")
    Mix.shell().info("   Consistency Rate: #{Float.round(evidence_validations.consistent_sources / evidence_validations.total_evidence_sources * 100, 1)}%")
    Mix.shell().info("")

    Mix.shell().info("   📊 EVIDENCE SOURCE STATUS:")
    Enum.each(evidence_validations.evidence_validations, fn validation ->
      status_symbol = case validation.evidence_consistency.status do
        :consistent -> "✅"
        :inconsistent -> "❌"
      end

      Mix.shell().info("     #{status_symbol} #{String.upcase(to_string(validation.system))} (#{String.upcase(to_string(validation.evidence_type))})")
      Mix.shell().info("        Consistency: #{Float.round(validation.evidence_consistency.consistency_score * 100, 1)}%")

      if not Enum.empty?(validation.evidence_consistency.issues) do
        Enum.each(validation.evidence_consistency.issues, fn issue ->
          Mix.shell().info("        Issue: #{issue}")
        end)
      end
    end)
  end

  defp show_comprehensive_validation_results(results, verbose) do
    # Overall Health Status
    show_overall_health_status(results.overall_health)
    Mix.shell().info("")

    # System Validations Summary
    Mix.shell().info("🔍 SYSTEM VALIDATION SUMMARY")
    show_system_validations_summary(results.system_validations)
    Mix.shell().info("")

    # Integration Validations Summary
    Mix.shell().info("🔗 INTEGRATION VALIDATION SUMMARY")
    show_integration_validations_summary(results.integration_validations)
    Mix.shell().info("")

    # Evidence Validation Summary
    Mix.shell().info("📊 EVIDENCE VALIDATION SUMMARY")
    show_evidence_validation_result(results.evidence_validations)
    Mix.shell().info("")

    # Healing Recommendations
    if not Enum.empty?(results.healing_recommendations) do
      Mix.shell().info("🏥 HEALING RECOMMENDATIONS")
      show_healing_recommendations(results.healing_recommendations)
      Mix.shell().info("")
    end

    # Detailed Information (if verbose)
    if verbose do
      show_detailed_validation_information(results)
    end
  end

  defp show_overall_health_status(overall_health) do
    status_symbol = case overall_health.status do
      :healthy -> "🟢"
      :warning -> "🟡"
      :critical -> "🔴"
    end

    Mix.shell().info("🎯 OVERALL PLATFORM HEALTH")
    Mix.shell().info("   #{status_symbol} Status: #{String.upcase(to_string(overall_health.status))}")
    Mix.shell().info("   Health Score: #{Float.round(overall_health.health_score * 100, 1)}%")
    Mix.shell().info("")

    Mix.shell().info("   📊 COMPONENT SCORES:")
    Mix.shell().info("     • System Health: #{Float.round(overall_health.component_scores.system_health * 100, 1)}%")
    Mix.shell().info("     • Integration Health: #{Float.round(overall_health.component_scores.integration_health * 100, 1)}%")
    Mix.shell().info("     • Dependency Health: #{Float.round(overall_health.component_scores.dependency_health * 100, 1)}%")
    Mix.shell().info("     • Evidence Health: #{Float.round(overall_health.component_scores.evidence_health * 100, 1)}%")

    if not Enum.empty?(overall_health.critical_issues) do
      Mix.shell().info("")
      Mix.shell().error("🚨 CRITICAL ISSUES:")
      Enum.each(overall_health.critical_issues, fn issue ->
        Mix.shell().error("     • #{issue}")
      end)
    end
  end

  defp show_system_validations_summary(system_validations) do
    healthy_count = Enum.count(system_validations, &(&1.status == :healthy))
    warning_count = Enum.count(system_validations, &(&1.status == :warning))
    critical_count = Enum.count(system_validations, &(&1.status == :critical))

    Mix.shell().info("   Total Systems: #{length(system_validations)}")
    Mix.shell().info("   🟢 Healthy: #{healthy_count}")
    Mix.shell().info("   🟡 Warning: #{warning_count}")
    Mix.shell().info("   🔴 Critical: #{critical_count}")
    Mix.shell().info("")

    # Show system status overview
    Enum.each(system_validations, fn system ->
      status_symbol = case system.status do
        :healthy -> "🟢"
        :warning -> "🟡"
        :critical -> "🔴"
        :unknown -> "⚪"
      end

      Mix.shell().info("   #{status_symbol} #{String.upcase(to_string(system.system))}: #{Float.round(system.health_score * 100, 1)}%")
    end)
  end

  defp show_integration_validations_summary(integration_validations) do
    healthy_count = Enum.count(integration_validations, &(&1.integration_result.status == :healthy))
    warning_count = Enum.count(integration_validations, &(&1.integration_result.status == :warning))
    critical_count = Enum.count(integration_validations, &(&1.integration_result.status == :critical))

    Mix.shell().info("   Total Integrations: #{length(integration_validations)}")
    Mix.shell().info("   🟢 Healthy: #{healthy_count}")
    Mix.shell().info("   🟡 Warning: #{warning_count}")
    Mix.shell().info("   🔴 Critical: #{critical_count}")
    Mix.shell().info("")

    # Show integration issues
    problematic_integrations = Enum.filter(integration_validations, fn integration ->
      integration.integration_result.status != :healthy
    end)

    if not Enum.empty?(problematic_integrations) do
      Mix.shell().info("   ⚠️  INTEGRATION ISSUES:")
      Enum.each(problematic_integrations, fn integration ->
        status_symbol = case integration.integration_result.status do
          :warning -> "🟡"
          :critical -> "🔴"
        end

        Mix.shell().info("     #{status_symbol} #{integration.system_from} → #{integration.system_to}")
        Mix.shell().info("        Score: #{Float.round(integration.integration_result.integration_score * 100, 1)}%")

        if not Enum.empty?(integration.integration_result.issues) do
          Enum.each(integration.integration_result.issues, fn issue ->
            Mix.shell().info("        Issue: #{issue}")
          end)
        end
      end)
    end
  end

  defp show_healing_recommendations(recommendations) do
    Enum.with_index(recommendations, 1)
    |> Enum.each(fn {recommendation, index} ->
      Mix.shell().info("   #{index}. #{recommendation}")
    end)
  end

  defp show_detailed_validation_information(results) do
    Mix.shell().info("📋 DETAILED VALIDATION INFORMATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # Dependency Validation Details
    Mix.shell().info("   🔗 DEPENDENCY VALIDATION DETAILS:")
    Enum.each(results.dependency_validations.dependency_validations, fn dep_val ->
      status_symbol = case dep_val.dependency_health.status do
        :healthy -> "🟢"
        :warning -> "🟡"
        :critical -> "🔴"
      end

      Mix.shell().info("     #{status_symbol} #{dep_val.from} → #{dep_val.to} (#{dep_val.relationship})")
      Mix.shell().info("        Health Score: #{Float.round(dep_val.dependency_health.score * 100, 1)}%")

      if Map.has_key?(dep_val.dependency_health, :issues) and not Enum.empty?(dep_val.dependency_health.issues) do
        Enum.each(dep_val.dependency_health.issues, fn issue ->
          Mix.shell().info("        Issue: #{issue}")
        end)
      end
    end)

    Mix.shell().info("")

    # Validation Summary
    summary = results.validation_summary

    Mix.shell().info("   📊 VALIDATION SUMMARY:")
    Mix.shell().info("     Overall Status: #{String.upcase(to_string(summary.overall_status))}")
    Mix.shell().info("     Health Percentage: #{summary.health_percentage}%")
    Mix.shell().info("     Critical Issues: #{summary.critical_issues_count}")
    Mix.shell().info("     Systems Healthy: #{if(summary.systems_healthy, do: "YES", else: "NO")}")
    Mix.shell().info("     Integrations Healthy: #{if(summary.integrations_healthy, do: "YES", else: "NO")}")
    Mix.shell().info("     Evidence Consistent: #{if(summary.evidence_consistent, do: "YES", else: "NO")}")
  end
end
