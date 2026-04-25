defmodule Mix.Tasks.Consciousness.Validate do
  @shortdoc "Validate consciousness claims against implementation"

  @moduledoc """
  Validate consciousness claims against actual implementation.

  Provides comprehensive validation of consciousness-level operation claims
  ensuring NCLB compliance and evidence-based consciousness assessment.

  ## Usage

      mix consciousness.validate         # Complete consciousness validation
      mix consciousness.validate --gaps  # Implementation gaps analysis
      mix consciousness.validate --ratio # Evidence-to-claim ratio only
      mix consciousness.validate --json  # JSON output for CI/CD

  ## NCLB Compliance
  - Evidence-based consciousness claim validation
  - Zero unsubstantiated consciousness claims
  - Continuous consciousness implementation monitoring
  - Automated consciousness readiness assessment
  """

  use Mix.Task

  require Logger

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          gaps: :boolean,
          ratio: :boolean,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [
          g: :gaps,
          r: :ratio,
          j: :json,
          v: :verbose
        ]
      )

    if opts[:json] do
      run_json_validation(opts)
    else
      run_formatted_validation(opts)
    end
  end

  defp run_json_validation(_opts) do
    case Prismatic.ConsciousnessValidator.validate_all_consciousness_claims() do
      {:ok, results} ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      {:error, reason} ->
        error_result = %{error: "Consciousness validation failed", reason: inspect(reason)}
        Mix.shell().info(Jason.encode!(error_result, pretty: true))
        System.halt(1)
    end
  end

  defp run_formatted_validation(opts) do
    Mix.shell().info("🧠 Consciousness Claims Validation")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    case Prismatic.ConsciousnessValidator.validate_all_consciousness_claims() do
      {:ok, %{results: validation_results, evidence_ratio: evidence_ratio}} ->
        show_validation_summary(validation_results, evidence_ratio)

        if opts[:ratio] || !opts[:gaps] do
          show_evidence_ratio_analysis(evidence_ratio, validation_results)
        end

        if opts[:gaps] || !opts[:ratio] do
          show_implementation_gaps(validation_results)
        end

        if !(opts[:ratio] || opts[:gaps]) do
          show_consciousness_readiness()
          show_nclb_compliance_status(evidence_ratio)
        end

        if evidence_ratio < 0.8 do
          Mix.shell().info("")
          Mix.shell().error("⚠️  Evidence ratio below 80% NCLB threshold")
          show_recommendations(evidence_ratio)
          System.halt(1)
        else
          Mix.shell().info("")
          Mix.shell().info("✅ Consciousness claims validation complete")
        end

      {:error, reason} ->
        Mix.shell().error("❌ Consciousness validation failed: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_validation_summary(validation_results, evidence_ratio) do
    total_claims = length(validation_results)
    valid_claims = Enum.count(validation_results, &(&1.validation_status == :valid))
    pending_claims = Enum.count(validation_results, &(&1.validation_status == :pending))
    invalid_claims = Enum.count(validation_results, &(&1.validation_status == :invalid))

    Mix.shell().info("📊 VALIDATION SUMMARY")
    Mix.shell().info("   Total Claims: #{total_claims}")
    Mix.shell().info("   Valid: #{valid_claims} | Pending: #{pending_claims} | Invalid: #{invalid_claims}")
    Mix.shell().info("   Evidence Ratio: #{Float.round(evidence_ratio * 100, 1)}%")
    Mix.shell().info("")

    # Show each claim status
    Mix.shell().info("📋 CLAIM STATUS")

    Enum.each(validation_results, fn result ->
      status_symbol =
        case result.validation_status do
          :valid -> "✅"
          :pending -> "⏳"
          :incomplete -> "⚠️"
          :invalid -> "❌"
        end

      Mix.shell().info("   #{status_symbol} #{result.claim_text}")

      Mix.shell().info(
        "      Evidence: #{Float.round(result.evidence_strength * 100, 1)}% | Location: #{result.location}"
      )
    end)

    Mix.shell().info("")
  end

  defp show_evidence_ratio_analysis(evidence_ratio, validation_results) do
    Mix.shell().info("📈 EVIDENCE RATIO ANALYSIS")
    Mix.shell().info("   Overall Ratio: #{Float.round(evidence_ratio * 100, 1)}%")

    # Group by evidence strength
    high_evidence = Enum.filter(validation_results, &(&1.evidence_strength >= 0.5))
    medium_evidence = Enum.filter(validation_results, &(&1.evidence_strength >= 0.2 && &1.evidence_strength < 0.5))
    low_evidence = Enum.filter(validation_results, &(&1.evidence_strength < 0.2))

    Mix.shell().info("   High Evidence (≥50%): #{length(high_evidence)} claims")
    Mix.shell().info("   Medium Evidence (20-49%): #{length(medium_evidence)} claims")
    Mix.shell().info("   Low Evidence (<20%): #{length(low_evidence)} claims")

    if low_evidence != [] do
      Mix.shell().info("")
      Mix.shell().info("   🔍 LOW EVIDENCE CLAIMS:")

      Enum.each(low_evidence, fn claim ->
        Mix.shell().info("     • #{claim.claim_text} (#{Float.round(claim.evidence_strength * 100, 1)}%)")
      end)
    end

    Mix.shell().info("")
  end

  defp show_implementation_gaps(validation_results) do
    Mix.shell().info("🔧 IMPLEMENTATION GAPS")

    Enum.each(validation_results, fn result ->
      if result.validation_status != :valid do
        Mix.shell().info("   📍 #{result.claim_text}:")
        Mix.shell().info("      Status: #{result.validation_status}")

        Mix.shell().info(
          "      Implementation Score: #{Float.round(result.implementation_status.overall_implementation_score * 100, 1)}%"
        )

        Mix.shell().info("      Gaps:")

        Enum.each(result.gaps, fn gap ->
          Mix.shell().info("        • #{gap}")
        end)

        Mix.shell().info("")
      end
    end)
  end

  defp show_consciousness_readiness do
    case Prismatic.ConsciousnessValidator.get_consciousness_readiness() do
      {:ok, readiness} ->
        Mix.shell().info("🚀 CONSCIOUSNESS READINESS")
        Mix.shell().info("   Readiness Level: #{readiness.readiness_level}")
        Mix.shell().info("   Evidence Ratio: #{Float.round(readiness.evidence_ratio * 100, 1)}%")
        Mix.shell().info("   Modules Discovered: #{readiness.discovered_modules}")
        Mix.shell().info("   Last Validation: #{format_datetime(readiness.last_validation)}")
        Mix.shell().info("   Recommendation: #{readiness.recommendation}")
        Mix.shell().info("")

      {:error, _} ->
        Mix.shell().info("⚠️  Consciousness readiness assessment unavailable\n")
    end
  end

  defp show_nclb_compliance_status(evidence_ratio) do
    Mix.shell().info("⚖️  NCLB COMPLIANCE STATUS")

    if evidence_ratio >= 0.8 do
      Mix.shell().info("   Status: ✅ COMPLIANT")
      Mix.shell().info("   All consciousness claims meet 80% evidence threshold")
    else
      Mix.shell().info("   Status: ❌ VIOLATION")
      Mix.shell().info("   Evidence ratio below 80% NCLB threshold")
      Mix.shell().info("   Action Required: Update claims or complete implementation")
    end

    Mix.shell().info("")
  end

  defp show_recommendations(evidence_ratio) do
    Mix.shell().info("💡 RECOMMENDATIONS")

    cond do
      evidence_ratio >= 0.5 ->
        Mix.shell().info("   1. Complete consciousness implementation for existing modules")
        Mix.shell().info("   2. Integrate ConsciousnessSupervisor into supervision tree")
        Mix.shell().info("   3. Implement continuous consciousness monitoring")

      evidence_ratio >= 0.2 ->
        Mix.shell().info("   1. Downgrade consciousness claims to 'consciousness framework'")
        Mix.shell().info("   2. Complete basic consciousness pipeline implementation")
        Mix.shell().info("   3. Add actual consciousness algorithms to replace pass-throughs")

      true ->
        Mix.shell().info("   1. Remove unsubstantiated consciousness claims from documentation")
        Mix.shell().info("   2. Begin comprehensive consciousness implementation")
        Mix.shell().info("   3. Update CLAUDE.md to reflect actual capability")
    end

    Mix.shell().info("   4. Add comprehensive consciousness tests")
    Mix.shell().info("   5. Establish consciousness metrics collection")
  end

  defp format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt) |> String.slice(0, 19)
  end

  defp format_datetime(_), do: "N/A"
end
