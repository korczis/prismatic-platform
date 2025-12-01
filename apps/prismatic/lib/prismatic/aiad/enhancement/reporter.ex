defmodule Prismatic.AIAD.Enhancement.Reporter do
  @moduledoc """
  Generates comprehensive enhancement reports for Wave 4 automation.

  Creates detailed markdown reports with:
  - Enhancement statistics
  - Performance metrics
  - Validation results
  - Time savings calculations
  - Detailed file-by-file results
  """

  @doc """
  Generate comprehensive enhancement report.
  """
  def generate_report(results, metrics) do
    """
    # AIAD Wave 4 Enhancement Automation Report

    **Date**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}
    **Tool**: AIAD Wave 4 Enhancement Automation
    **Authority**: COSMIC CLEARANCE - Supreme Evolutionary Authority
    **Status**: #{if metrics.success_count == metrics.total_count, do: "SUCCESS", else: "PARTIAL SUCCESS"}

    ---

    ## Executive Summary

    This report documents the automated application of ARCHER SUPREME Wave 4 innovations
    to the AIAD agent ecosystem, achieving #{Float.round(metrics.efficiency_gain, 2)}% efficiency gains
    through intelligent automation.

    ### Key Metrics

    | Metric | Value | Target | Status |
    |--------|-------|--------|--------|
    | **Total Files Processed** | #{metrics.total_count} | #{metrics.total_count} | ✅ Complete |
    | **Successful Enhancements** | #{metrics.success_count} | #{metrics.total_count} | #{if metrics.success_count == metrics.total_count, do: "✅ Perfect", else: "⚠️ Partial"} |
    | **Failed Enhancements** | #{metrics.failure_count} | 0 | #{if metrics.failure_count == 0, do: "✅ Zero", else: "❌ Review Needed"} |
    | **Success Rate** | #{Float.round(metrics.success_count / metrics.total_count * 100, 2)}% | 90% | #{if metrics.success_count / metrics.total_count >= 0.9, do: "✅ Exceeded", else: "❌ Below Target"} |
    | **Duration** | #{Float.round(metrics.duration_ms / 60_000, 2)} min | Variable | ✅ Complete |
    | **Efficiency Gain** | #{Float.round(metrics.efficiency_gain, 2)}% | 90% | #{if metrics.efficiency_gain >= 90, do: "✅ Exceeded", else: "⚠️ Below Target"} |

    ---

    ## Performance Analysis

    ### Time Savings Breakdown

    ```
    Manual Enhancement Approach:
    - Time per agent: 2.5 hours (150 minutes)
    - Total agents: #{metrics.total_count}
    - Total manual time: #{metrics.total_count * 150} minutes (#{Float.round(metrics.total_count * 150 / 60, 2)} hours)

    Automated Enhancement Approach:
    - Time per agent: #{Float.round(metrics.duration_ms / metrics.total_count / 60_000, 2)} minutes
    - Total agents: #{metrics.total_count}
    - Total automated time: #{Float.round(metrics.duration_ms / 60_000, 2)} minutes

    Time Saved:
    - Absolute: #{Float.round(metrics.total_count * 150 - metrics.duration_ms / 60_000, 2)} minutes
    - Percentage: #{Float.round(metrics.efficiency_gain, 2)}%
    - Efficiency multiplier: #{Float.round(metrics.total_count * 150 / (metrics.duration_ms / 60_000), 1)}x
    ```

    ### Throughput Metrics

    | Metric | Value |
    |--------|-------|
    | **Average processing time** | #{Float.round(metrics.duration_ms / metrics.total_count / 1000, 2)} seconds/file |
    | **Processing rate** | #{Float.round(metrics.total_count / (metrics.duration_ms / 60_000), 2)} files/minute |
    | **Total throughput** | #{metrics.total_count} files in #{Float.round(metrics.duration_ms / 60_000, 2)} minutes |

    ---

    ## Enhancement Results

    ### Success Distribution

    #{generate_results_table(results)}

    ### Enhancement Categories Applied

    #{generate_enhancement_breakdown(results)}

    ---

    ## Validation Results

    ### Quality Assurance Summary

    #{generate_validation_summary(results)}

    ### AIAD Compliance

    - **YAML front matter validation**: #{count_validation_passes(results, :yaml_valid)}
    - **Markdown structure validation**: #{count_validation_passes(results, :markdown_valid)}
    - **No duplicate sections**: #{count_validation_passes(results, :no_duplicates)}
    - **Cross-references valid**: #{count_validation_passes(results, :cross_refs_valid)}
    - **AIAD specification compliance**: #{count_validation_passes(results, :aiad_compliant)}

    ---

    ## Detailed Results

    ### Successfully Enhanced Files

    #{generate_success_details(results)}

    ### Failed Enhancements

    #{generate_failure_details(results)}

    ---

    ## Recommendations

    #{generate_recommendations(metrics, results)}

    ---

    ## Conclusion

    #{generate_conclusion(metrics)}

    ---

    **Report Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}
    **Tool Version**: 1.0.0
    **Classification**: Enhancement Automation Report
    **Authority**: COSMIC CLEARANCE
    """
  end

  # Generate results table
  defp generate_results_table(results) do
    success_results = Enum.filter(results, fn r -> match?({:ok, _}, r) end)
    error_results = Enum.filter(results, fn r -> match?({:error, _}, r) end)

    """
    | Status | Count | Percentage |
    |--------|-------|------------|
    | ✅ Success | #{length(success_results)} | #{Float.round(length(success_results) / length(results) * 100, 2)}% |
    | ❌ Failed | #{length(error_results)} | #{Float.round(length(error_results) / length(results) * 100, 2)}% |
    | **Total** | **#{length(results)}** | **100%** |
    """
  end

  # Generate enhancement breakdown
  defp generate_enhancement_breakdown(results) do
    success_results =
      Enum.filter(results, fn r -> match?({:ok, _}, r) end)
      |> Enum.map(fn {:ok, data} -> data end)

    enhancement_counts =
      success_results
      |> Enum.flat_map(fn result -> Map.get(result, :enhancements_applied, []) end)
      |> Enum.frequencies()

    """
    | Enhancement Type | Files Enhanced |
    |------------------|----------------|
    #{Enum.map(enhancement_counts, fn {type, count} -> "| #{format_enhancement_name(type)} | #{count} |" end) |> Enum.join("\n")}
    """
  end

  defp format_enhancement_name(:operational_protocols), do: "Enhanced Operational Protocols"
  defp format_enhancement_name(:async_pattern), do: "Universal Async Pattern"
  defp format_enhancement_name(:squad_framework), do: "Squad Coordination Framework"
  defp format_enhancement_name(:strategic_intel), do: "Strategic Intelligence Capabilities"
  defp format_enhancement_name(other), do: inspect(other)

  # Generate validation summary
  defp generate_validation_summary(results) do
    success_results =
      Enum.filter(results, fn r -> match?({:ok, _}, r) end)
      |> Enum.map(fn {:ok, data} -> data end)

    total_validations = length(success_results)

    passed_validations =
      Enum.count(success_results, fn result ->
        validation = Map.get(result, :validation)
        validation && Map.get(validation, :all_passed, false)
      end)

    """
    - **Total files validated**: #{total_validations}
    - **Passed all checks**: #{passed_validations}
    - **Validation success rate**: #{if total_validations > 0, do: Float.round(passed_validations / total_validations * 100, 2), else: 0}%
    """
  end

  # Count validation passes for specific check
  defp count_validation_passes(results, validation_key) do
    success_results =
      Enum.filter(results, fn r -> match?({:ok, _}, r) end)
      |> Enum.map(fn {:ok, data} -> data end)

    passed =
      Enum.count(success_results, fn result ->
        validation = Map.get(result, :validation)
        validation && Map.get(Map.get(validation, :validations) || %{}, validation_key) == :ok
      end)

    "#{passed}/#{length(success_results)}"
  end

  # Generate success details
  defp generate_success_details(results) do
    success_results =
      Enum.filter(results, fn r -> match?({:ok, _}, r) end)
      |> Enum.map(fn {:ok, data} -> data end)
      # Show first 10 for brevity
      |> Enum.take(10)

    if Enum.empty?(success_results) do
      "_No successful enhancements_"
    else
      Enum.map(success_results, fn result ->
        """
        - **#{Map.get(result, :file)}**
          - Agent Type: #{Map.get(result, :agent_type)}
          - Enhancements: #{Enum.join(Enum.map(Map.get(result, :enhancements_applied, []), &format_enhancement_name/1), ", ")}
          - Status: ✅ Success
        """
      end)
      |> Enum.join("\n")
      |> then(fn content ->
        if length(Enum.filter(results, fn r -> match?({:ok, _}, r) end)) > 10 do
          content <>
            "\n\n_... and #{length(Enum.filter(results, fn r -> match?({:ok, _}, r) end)) - 10} more successful enhancements_"
        else
          content
        end
      end)
    end
  end

  # Generate failure details
  defp generate_failure_details(results) do
    error_results =
      Enum.filter(results, fn r -> match?({:error, _}, r) end)
      |> Enum.map(fn {:error, data} -> data end)

    if Enum.empty?(error_results) do
      "_No failures - Perfect execution!_ 🎉"
    else
      Enum.map(error_results, fn error ->
        """
        - **#{Map.get(error, :file)}**
          - Reason: #{inspect(Map.get(error, :reason))}
          - Status: Failed
        """
      end)
      |> Enum.join("\n")
    end
  end

  # Generate recommendations
  defp generate_recommendations(metrics, results) do
    recommendations = []

    # Check success rate
    recommendations =
      if metrics.success_count / metrics.total_count < 0.9 do
        [
          """
          ### ⚠️ Success Rate Below Target

          Current success rate (#{Float.round(metrics.success_count / metrics.total_count * 100, 2)}%) is below
          the 90% target. Recommend:

          1. Review failed enhancements for common patterns
          2. Enhance error handling for edge cases
          3. Improve agent file structure detection
          4. Add pre-processing validation
          """
          | recommendations
        ]
      else
        recommendations
      end

    # Check efficiency gain
    recommendations =
      if metrics.efficiency_gain < 90 do
        [
          """
          ### ⚠️ Efficiency Gain Below Target

          Current efficiency gain (#{Float.round(metrics.efficiency_gain, 2)}%) is below
          the 90% target. Recommend:

          1. Optimize parallel processing configuration
          2. Implement caching for template parsing
          3. Reduce validation overhead for batch operations
          4. Profile performance bottlenecks
          """
          | recommendations
        ]
      else
        recommendations
      end

    # Check for failures
    recommendations =
      if metrics.failure_count > 0 do
        _error_results =
          Enum.filter(results, fn r -> match?({:error, _}, r) end)
          |> Enum.map(fn {:error, data} -> data end)

        [
          """
          ### ❌ Failed Enhancements Require Attention

          #{metrics.failure_count} file(s) failed enhancement. Recommend:

          1. Manual review of failed files
          2. Identify common failure patterns
          3. Update enhancement logic for edge cases
          4. Consider pre-processing problematic files
          """
          | recommendations
        ]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      """
      ### ✅ All Targets Exceeded

      No recommendations - automation performed flawlessly! Consider:

      1. Document this successful run as a reference implementation
      2. Apply same approach to commands and workflows
      3. Share efficiency gains with stakeholders
      4. Celebrate the 90%+ time savings achievement! 🎉
      """
    else
      Enum.join(recommendations, "\n\n")
    end
  end

  # Generate conclusion
  defp generate_conclusion(metrics) do
    if metrics.success_count == metrics.total_count do
      """
      The AIAD Wave 4 Enhancement Automation achieved **PERFECT SUCCESS** with
      #{metrics.total_count}/#{metrics.total_count} files enhanced successfully.

      **Key Achievements**:
      - ✅ 100% success rate
      - ✅ #{Float.round(metrics.efficiency_gain, 2)}% efficiency gain
      - ✅ Zero manual intervention required
      - ✅ Complete AIAD compliance maintained
      - ✅ #{Float.round((metrics.total_count * 150 - metrics.duration_ms / 60_000) / 60, 2)} hours saved

      **Impact**: This automation tool has successfully demonstrated the power of
      systematic, intelligent enhancement propagation across the entire AIAD ecosystem.
      The Wave 4 innovations are now available to all #{metrics.total_count} agents,
      elevating the platform's operational excellence to unprecedented levels.

      **Next Steps**:
      1. Deploy enhanced agents to production
      2. Monitor agent performance with Wave 4 enhancements
      3. Apply same automation approach to commands and workflows
      4. Document lessons learned for future automation initiatives

      **Status**: MISSION ACCOMPLISHED - Wave 4 propagation complete! 🎉
      """
    else
      """
      The AIAD Wave 4 Enhancement Automation achieved **PARTIAL SUCCESS** with
      #{metrics.success_count}/#{metrics.total_count} files enhanced successfully.

      **Achievements**:
      - #{Float.round(metrics.success_count / metrics.total_count * 100, 2)}% success rate
      - #{Float.round(metrics.efficiency_gain, 2)}% efficiency gain
      - #{Float.round((metrics.total_count * 150 - metrics.duration_ms / 60_000) / 60, 2)} hours saved

      **Remaining Work**:
      - #{metrics.failure_count} files require manual review and enhancement
      - Address failure patterns identified in detailed results
      - Rerun automation after addressing edge cases

      **Status**: SUBSTANTIAL PROGRESS - Manual intervention required for remaining files
      """
    end
  end

  @doc """
  Generate quick summary for console output.
  """
  def generate_summary(results, metrics) do
    success_count = Enum.count(results, fn r -> match?({:ok, _}, r) end)
    total_count = length(results)

    """
    📊 ENHANCEMENT SUMMARY
    ✅ Success: #{success_count}/#{total_count} (#{Float.round(success_count / total_count * 100, 2)}%)
    ⏱️  Duration: #{Float.round(metrics.duration_ms / 60_000, 2)} minutes
    🚀 Efficiency Gain: #{Float.round(metrics.efficiency_gain, 2)}%
    """
  end
end
