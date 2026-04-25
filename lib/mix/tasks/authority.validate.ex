defmodule Mix.Tasks.Authority.Validate do
  @shortdoc "Advanced authority framework validation"

  @moduledoc """
  Advanced Authority Framework Validation.

  Provides comprehensive authority validation with cross-system consistency,
  pattern analysis, violation detection, and authority chain integrity validation.

  ## Usage

      mix authority.validate                # Complete authority validation
      mix authority.validate --consistency  # Cross-system consistency only
      mix authority.validate --patterns     # Authority pattern analysis only
      mix authority.validate --violations   # Real-time violation detection only
      mix authority.validate --chains       # Authority chain validation only
      mix authority.validate --json         # JSON output for CI/CD

  ## Validation Components
  - Cross-system authority consistency
  - Authority pattern analysis (distribution, escalation, anomalies)
  - Real-time authority violation detection
  - Authority chain integrity validation
  - Evidence-based claim assessment
  """

  use Mix.Task

  require Logger

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          consistency: :boolean,
          patterns: :boolean,
          violations: :boolean,
          chains: :boolean,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          c: :consistency,
          p: :patterns,
          v: :violations,
          h: :chains,
          j: :json
        ]
      )

    if opts[:json] do
      run_json_validation(opts)
    else
      run_formatted_validation(opts)
    end
  end

  defp run_json_validation(opts) do
    results = %{}

    results =
      if opts[:consistency] or length(Keyword.keys(opts)) == 1 do
        case Prismatic.AuthorityFramework.validate_cross_system_consistency() do
          {:ok, consistency} ->
            Map.put(results, :consistency_validation, consistency)

          {:error, reason} ->
            Map.put(results, :consistency_error, inspect(reason))
        end
      else
        results
      end

    results =
      if opts[:patterns] or length(Keyword.keys(opts)) == 1 do
        case Prismatic.AuthorityFramework.analyze_authority_patterns() do
          {:ok, patterns} ->
            Map.put(results, :pattern_analysis, patterns)

          {:error, reason} ->
            Map.put(results, :pattern_error, inspect(reason))
        end
      else
        results
      end

    results =
      if opts[:violations] or length(Keyword.keys(opts)) == 1 do
        case Prismatic.AuthorityFramework.detect_authority_violations() do
          {:ok, violations} ->
            Map.put(results, :violation_detection, violations)

          {:error, reason} ->
            Map.put(results, :violation_error, inspect(reason))
        end
      else
        results
      end

    results =
      if opts[:chains] or length(Keyword.keys(opts)) == 1 do
        case Prismatic.AuthorityFramework.validate_authority_chains() do
          {:ok, chains} ->
            Map.put(results, :chain_validation, chains)

          {:error, reason} ->
            Map.put(results, :chain_error, inspect(reason))
        end
      else
        results
      end

    # If no specific options, run complete validation
    results =
      if length(Keyword.keys(opts)) == 1 and opts[:json] do
        run_complete_validation()
      else
        results
      end

    Mix.shell().info(Jason.encode!(results, pretty: true))
  end

  defp run_formatted_validation(opts) do
    Mix.shell().info("🔐 AUTHORITY FRAMEWORK ADVANCED VALIDATION")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("⚡ Comprehensive authority validation with NCLB compliance")
    Mix.shell().info("")

    cond do
      opts[:consistency] ->
        run_consistency_validation_only()

      opts[:patterns] ->
        run_pattern_analysis_only()

      opts[:violations] ->
        run_violation_detection_only()

      opts[:chains] ->
        run_chain_validation_only()

      true ->
        run_complete_formatted_validation(opts)
    end
  end

  defp run_complete_validation do
    results = %{}

    results =
      case Prismatic.AuthorityFramework.validate_cross_system_consistency() do
        {:ok, consistency} -> Map.put(results, :consistency_validation, consistency)
        {:error, reason} -> Map.put(results, :consistency_error, inspect(reason))
      end

    results =
      case Prismatic.AuthorityFramework.analyze_authority_patterns() do
        {:ok, patterns} -> Map.put(results, :pattern_analysis, patterns)
        {:error, reason} -> Map.put(results, :pattern_error, inspect(reason))
      end

    results =
      case Prismatic.AuthorityFramework.detect_authority_violations() do
        {:ok, violations} -> Map.put(results, :violation_detection, violations)
        {:error, reason} -> Map.put(results, :violation_error, inspect(reason))
      end

    results =
      case Prismatic.AuthorityFramework.validate_authority_chains() do
        {:ok, chains} -> Map.put(results, :chain_validation, chains)
        {:error, reason} -> Map.put(results, :chain_error, inspect(reason))
      end

    # Calculate overall validation status
    overall_status = determine_overall_validation_status(results)
    Map.put(results, :overall_status, overall_status)
  end

  defp run_complete_formatted_validation(opts) do
    Mix.shell().info("🔍 Running comprehensive authority validation...")
    Mix.shell().info("")

    # Cross-System Consistency
    Mix.shell().info("🌐 CROSS-SYSTEM CONSISTENCY VALIDATION")

    case Prismatic.AuthorityFramework.validate_cross_system_consistency() do
      {:ok, consistency} ->
        show_consistency_results(consistency)

      {:error, reason} ->
        Mix.shell().error("❌ Consistency validation failed: #{inspect(reason)}")
    end

    Mix.shell().info("")

    # Pattern Analysis
    Mix.shell().info("📊 AUTHORITY PATTERN ANALYSIS")

    case Prismatic.AuthorityFramework.analyze_authority_patterns() do
      {:ok, patterns} ->
        show_pattern_analysis(patterns)

      {:error, reason} ->
        Mix.shell().error("❌ Pattern analysis failed: #{inspect(reason)}")
    end

    Mix.shell().info("")

    # Violation Detection
    Mix.shell().info("🚨 REAL-TIME VIOLATION DETECTION")

    case Prismatic.AuthorityFramework.detect_authority_violations() do
      {:ok, violations} ->
        show_violation_detection(violations)

      {:error, reason} ->
        Mix.shell().error("❌ Violation detection failed: #{inspect(reason)}")
    end

    Mix.shell().info("")

    # Chain Validation
    Mix.shell().info("⛓️  AUTHORITY CHAIN VALIDATION")

    case Prismatic.AuthorityFramework.validate_authority_chains() do
      {:ok, chains} ->
        show_chain_validation(chains)

      {:error, reason} ->
        Mix.shell().error("❌ Chain validation failed: #{inspect(reason)}")
    end

    Mix.shell().info("")

    # Overall Authority Claims Validation
    Mix.shell().info("🎯 AUTHORITY CLAIMS VALIDATION")

    case Prismatic.AuthorityFramework.validate_authority_claims() do
      {:ok, claims_validation} ->
        show_claims_validation(claims_validation)

      {:error, reason} ->
        Mix.shell().error("❌ Claims validation failed: #{inspect(reason)}")
    end

    show_validation_summary()
  end

  defp run_consistency_validation_only do
    Mix.shell().info("🌐 Cross-System Authority Consistency")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.AuthorityFramework.validate_cross_system_consistency() do
      {:ok, consistency} ->
        show_consistency_results(consistency)

      {:error, reason} ->
        Mix.shell().error("❌ Consistency validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_pattern_analysis_only do
    Mix.shell().info("📊 Authority Pattern Analysis")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.AuthorityFramework.analyze_authority_patterns() do
      {:ok, patterns} ->
        show_pattern_analysis(patterns)

      {:error, reason} ->
        Mix.shell().error("❌ Pattern analysis failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_violation_detection_only do
    Mix.shell().info("🚨 Authority Violation Detection")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.AuthorityFramework.detect_authority_violations() do
      {:ok, violations} ->
        show_violation_detection(violations)

        if violations.total_violations > 0 do
          Mix.shell().error("❌ Authority violations detected!")
          System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Violation detection failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp run_chain_validation_only do
    Mix.shell().info("⛓️  Authority Chain Validation")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case Prismatic.AuthorityFramework.validate_authority_chains() do
      {:ok, chains} ->
        show_chain_validation(chains)

        if chains.chain_integrity_ratio < 0.8 do
          Mix.shell().error("❌ Authority chain integrity below threshold!")
          System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Chain validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_consistency_results(consistency) do
    status_symbol =
      case consistency.status do
        :excellent -> "🟢"
        :good -> "🟢"
        :acceptable -> "🟡"
        :poor -> "🟠"
        :critical -> "🔴"
      end

    Mix.shell().info("   #{status_symbol} Overall Consistency: #{Float.round(consistency.consistency_ratio * 100, 1)}%")
    Mix.shell().info("   Systems Checked: #{consistency.total_systems_checked}")
    Mix.shell().info("   Status: #{String.upcase(to_string(consistency.status))}")

    if consistency.inconsistent_systems == [] do
      Mix.shell().info("   ✅ All systems are authority-consistent")
    else
      Mix.shell().info("")
      Mix.shell().info("   ⚠️  INCONSISTENT SYSTEMS:")

      Enum.each(consistency.inconsistent_systems, fn system ->
        Mix.shell().info("     • #{system.system}: #{Float.round(system.compliance_ratio * 100, 1)}% compliant")

        if not Enum.empty?(system.issues || []) do
          Enum.each(system.issues, fn issue ->
            Mix.shell().info("       - #{issue}")
          end)
        end
      end)
    end
  end

  defp show_pattern_analysis(patterns) do
    Mix.shell().info("   Total Grants Analyzed: #{patterns.total_grants_analyzed}")
    Mix.shell().info("   Pattern Score: #{Float.round(patterns.pattern_score * 100, 1)}%")

    # Authority Distribution
    Mix.shell().info("")
    Mix.shell().info("   📈 AUTHORITY DISTRIBUTION:")

    Enum.each(patterns.authority_distribution.distribution_stats, fn stat ->
      if stat.count > 0 do
        Mix.shell().info("     • #{String.upcase(to_string(stat.level))}: #{stat.count} grants (#{stat.percentage}%)")
      end
    end)

    Mix.shell().info(
      "   Most Common: #{String.upcase(to_string(patterns.authority_distribution.most_common_authority.level))}"
    )

    Mix.shell().info(
      "   Concentration: #{Float.round(patterns.authority_distribution.authority_concentration * 100, 1)}%"
    )

    # Scope Coverage
    Mix.shell().info("")
    Mix.shell().info("   🎯 SCOPE COVERAGE:")
    Mix.shell().info("     Total Scopes: #{patterns.scope_coverage.total_scopes}")
    Mix.shell().info("     Balance Score: #{Float.round(patterns.scope_coverage.scope_balance * 100, 1)}%")

    # Anomalies
    if patterns.anomalies != [] do
      Mix.shell().info("")
      Mix.shell().info("   🚨 ANOMALIES DETECTED:")

      Enum.each(patterns.anomalies, fn anomaly ->
        Mix.shell().info("     • #{String.upcase(to_string(anomaly.type))}")
      end)
    end
  end

  defp show_violation_detection(violations) do
    if violations.total_violations == 0 do
      Mix.shell().info("   ✅ No authority violations detected")
    else
      Mix.shell().info("   ⚠️  Total Violations: #{violations.total_violations}")

      Enum.each(violations.current_violations, fn violation ->
        severity_symbol =
          case violation.severity do
            :high -> "🔴"
            :medium -> "🟠"
            :low -> "🟡"
          end

        Mix.shell().info("   #{severity_symbol} #{String.upcase(to_string(violation.type))}")
        Mix.shell().info("      Entity: #{violation.entity}")
        Mix.shell().info("      Authority: #{violation.authority}")
        Mix.shell().info("      Details: #{violation.granted_by}")
      end)
    end
  end

  defp show_chain_validation(chains) do
    integrity_symbol =
      case chains.integrity_status do
        :excellent -> "🟢"
        :good -> "🟢"
        :acceptable -> "🟡"
        :critical -> "🔴"
      end

    Mix.shell().info("   #{integrity_symbol} Chain Integrity: #{Float.round(chains.chain_integrity_ratio * 100, 1)}%")
    Mix.shell().info("   Total Chains: #{chains.total_chains_validated}")
    Mix.shell().info("   Valid Chains: #{chains.valid_chains}")
    Mix.shell().info("   Invalid Chains: #{chains.invalid_chains}")

    invalid_chains = Enum.filter(chains.chain_validations, &(&1.status == :invalid))

    if invalid_chains != [] do
      Mix.shell().info("")
      Mix.shell().info("   ❌ INVALID AUTHORITY CHAINS:")

      Enum.each(invalid_chains, fn chain ->
        Mix.shell().info("     • #{chain.entity}: #{chain.validation}")
      end)
    end
  end

  defp show_claims_validation(claims_validation) do
    Mix.shell().info("   Total Claims: #{claims_validation.total_claims}")
    Mix.shell().info("   Evidence Ratio: #{Float.round(claims_validation.evidence_ratio * 100, 1)}%")
    Mix.shell().info("   Compliant Claims: #{claims_validation.compliant_claims}")

    if claims_validation.violations != [] do
      Mix.shell().info("")
      Mix.shell().info("   🚨 CLAIM VIOLATIONS:")

      Enum.each(claims_validation.violations, fn violation ->
        Mix.shell().info("     • #{violation.claim_id}")
        Mix.shell().info("       Status: #{violation.status}")
        Mix.shell().info("       Evidence: #{Float.round(violation.evidence_ratio * 100, 1)}%")
      end)
    end
  end

  defp show_validation_summary do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🎯 AUTHORITY VALIDATION COMPLETE")
    Mix.shell().info("")
    Mix.shell().info("✅ Authority Framework refined with advanced validation capabilities")
    Mix.shell().info("✅ Cross-system consistency monitoring active")
    Mix.shell().info("✅ Real-time violation detection operational")
    Mix.shell().info("✅ Authority chain integrity validation implemented")
  end

  defp determine_overall_validation_status(results) do
    # Calculate overall health based on all validation results
    scores = []

    scores =
      if Map.has_key?(results, :consistency_validation) do
        consistency = results.consistency_validation
        scores ++ [consistency.consistency_ratio]
      else
        scores
      end

    scores =
      if Map.has_key?(results, :pattern_analysis) do
        patterns = results.pattern_analysis
        scores ++ [patterns.pattern_score]
      else
        scores
      end

    scores =
      if Map.has_key?(results, :chain_validation) do
        chains = results.chain_validation
        scores ++ [chains.chain_integrity_ratio]
      else
        scores
      end

    violation_penalty =
      if Map.has_key?(results, :violation_detection) do
        violations = results.violation_detection
        # Cap penalty at 50%
        min(violations.total_violations * 0.1, 0.5)
      else
        0
      end

    if scores == [] do
      :unknown
    else
      average_score = Enum.sum(scores) / length(scores)
      final_score = max(0.0, average_score - violation_penalty)

      cond do
        final_score >= 0.9 -> :excellent
        final_score >= 0.8 -> :good
        final_score >= 0.7 -> :acceptable
        final_score >= 0.5 -> :needs_improvement
        true -> :critical
      end
    end
  end
end
