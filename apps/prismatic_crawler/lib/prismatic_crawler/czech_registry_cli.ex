defmodule PrismaticCrawler.CzechRegistryCli do
  @moduledoc """
  Command Line Interface for Czech Registry Investigation System

  Provides a comprehensive CLI for conducting automated Czech registry investigations
  with real-time progress tracking and detailed reporting.

  Usage:
    mix czech_registry.investigate "Zdenek Svoboda"
    mix czech_registry.status <investigation_id>
    mix czech_registry.report <investigation_id>
    mix czech_registry.list_investigations
  """

  alias PrismaticCrawler.{CzechRegistryCrawler, StateManager}
  require Logger

  @doc """
  Main CLI entry point for Czech registry investigation.
  """
  @spec main(term()) :: term()
  def main(args) do
    # Ensure applications are started
    Application.ensure_all_started(:prismatic_crawler)

    case args do
      ["investigate", target_name] ->
        investigate_target(target_name, %{})

      ["investigate", target_name | opts] ->
        parsed_opts = parse_investigation_options(opts)
        investigate_target(target_name, parsed_opts)

      ["status", investigation_id] ->
        show_investigation_status(investigation_id)

      ["report", investigation_id] ->
        show_investigation_report(investigation_id)

      ["list"] ->
        list_investigations()

      ["help"] ->
        show_help()

      _ ->
        show_help()
    end
  end

  @doc """
  Start comprehensive Czech registry investigation.
  """
  @spec investigate_target(term(), term()) :: term()
  def investigate_target(target_name, opts \\ %{}) do
    IO.puts("""
    ╔══════════════════════════════════════════════════════════════╗
    ║              CZECH REGISTRY INVESTIGATION SYSTEM             ║
    ║                   Comprehensive Due Diligence                ║
    ╚══════════════════════════════════════════════════════════════╝

    Target: #{target_name}
    Started: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}
    """)

    case CzechRegistryCrawler.investigate(target_name, opts) do
      {:ok, investigation_id} ->
        Logger.info("✓ Investigation initiated successfully")
        Logger.info("Investigation ID: #{investigation_id}")
        Logger.info("")

        # Start real-time monitoring
        monitor_investigation_progress(investigation_id)

      {:error, reason} ->
        Logger.info("✗ Failed to start investigation: #{inspect(reason)}")
    end
  end

  @doc """
  Show current investigation status.
  """
  @spec show_investigation_status(term()) :: term()
  def show_investigation_status(investigation_id) do
    case StateManager.get_investigation_status(investigation_id) do
      {:ok, status} ->
        display_investigation_status(investigation_id, status)

      {:error, :not_found} ->
        Logger.info("Investigation not found: #{investigation_id}")

      {:error, reason} ->
        Logger.info("Error retrieving status: #{inspect(reason)}")
    end
  end

  @doc """
  Show comprehensive investigation report.
  """
  @spec show_investigation_report(term()) :: term()
  def show_investigation_report(investigation_id) do
    case StateManager.get_investigation_report(investigation_id) do
      {:ok, report} ->
        display_comprehensive_report(investigation_id, report)

      {:error, :not_found} ->
        Logger.info("Investigation report not found: #{investigation_id}")
        Logger.info("The investigation may still be in progress.")

      {:error, reason} ->
        Logger.info("Error retrieving report: #{inspect(reason)}")
    end
  end

  @doc """
  List all investigations.
  """
  @spec list_investigations() :: list()
  def list_investigations do
    # Get all investigation statuses from state manager
    case get_all_investigations() do
      [] ->
        Logger.info("No investigations found.")

      investigations ->
        IO.puts("""
        ╔══════════════════════════════════════════════════════════════╗
        ║                    INVESTIGATION REGISTRY                    ║
        ╚══════════════════════════════════════════════════════════════╝
        """)

        Enum.each(investigations, fn {investigation_id, status} ->
          display_investigation_summary(investigation_id, status)
        end)
    end
  end

  # Private Implementation

  defp monitor_investigation_progress(investigation_id) do
    Logger.info("Monitoring investigation progress (Ctrl+C to stop monitoring)...")
    Logger.info("")

    # Start monitoring loop
    monitor_loop(investigation_id, 0)
  end

  defp monitor_loop(investigation_id, iteration) do
    case StateManager.get_investigation_status(investigation_id) do
      {:ok, status} ->
        clear_screen()
        display_progress_screen(investigation_id, status, iteration)

        case Map.get(status, :status) do
          :completed ->
            Logger.info("")
            Logger.info("🎉 Investigation completed successfully!")
            Logger.info("")
            Logger.info("To view the comprehensive report, run:")
            Logger.info("mix czech_registry.report #{investigation_id}")

          :failed ->
            Logger.info("")
            Logger.info("❌ Investigation failed.")

            if Map.get(status, :error) do
              Logger.info("Error: #{Map.get(status, :error)}")
            end

          _ ->
            # ARCHER SUPREME CHARLIE SQUAD FIX: Responsive monitoring with cancellation
            receive do
              {:force_refresh} ->
                :ok

              {:stop_monitoring} ->
                :halt

              {:update_progress, _new_status} ->
                # Allow external progress updates
                :ok
            after
              5000 -> :ok
            end

            monitor_loop(investigation_id, iteration + 1)
        end

      {:error, :not_found} ->
        Logger.info("Investigation not found. It may have been completed or removed.")

      {:error, reason} ->
        Logger.info("Error monitoring investigation: #{inspect(reason)}")
    end
  end

  defp display_progress_screen(investigation_id, status, iteration) do
    current_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()

    IO.puts("""
    ╔══════════════════════════════════════════════════════════════╗
    ║              CZECH REGISTRY INVESTIGATION                    ║
    ║                    Live Progress Monitor                     ║
    ╚══════════════════════════════════════════════════════════════╝

    Investigation ID: #{investigation_id}
    Current Time: #{current_time}
    Refresh Count: #{iteration}

    STATUS: #{format_status(Map.get(status, :status))}
    """)

    if Map.get(status, :current_phase) do
      IO.puts("Current Phase: #{format_phase(Map.get(status, :current_phase))}")
    end

    if Map.get(status, :current_registry) do
      Logger.info("Current Registry: #{Map.get(status, :current_registry)}")
    end

    if Map.get(status, :search_strategies) do
      IO.puts("Search Strategies: #{length(Map.get(status, :search_strategies))} strategies")
    end

    if Map.get(status, :confidence_level) do
      Logger.info("Search Confidence: #{Map.get(status, :confidence_level)}%")
    end

    if Map.get(status, :preliminary_results) do
      total_records = count_preliminary_records(Map.get(status, :preliminary_results))
      Logger.info("Records Found: #{total_records} records so far")
    end

    if Map.get(status, :total_records_found) do
      Logger.info("Total Records: #{Map.get(status, :total_records_found)} records")
    end

    if Map.get(status, :correlation_strength) do
      Logger.info("Correlation Confidence: #{Map.get(status, :correlation_strength)}%")
    end

    Logger.info("")
    display_registry_progress(status)
  end

  defp display_registry_progress(status) do
    Logger.info("Registry Progress:")
    Logger.info("─────────────────")

    registries = [
      {"ARES Business Registry", :ares, "🏢"},
      {"Commercial Register", :justice_or, "⚖️"},
      {"Property Registry", :cuzk, "🏠"},
      {"Insolvency Registry", :isir, "📋"},
      {"Court Registry", :court_registry, "🏛️"},
      {"Statistical Office", :czso, "📊"},
      {"Professional Registries", :professional, "👔"}
    ]

    Enum.each(registries, fn {name, key, icon} ->
      progress_status = get_registry_progress_status(status, key)
      Logger.info("#{icon} #{String.pad_trailing(name, 25)} #{progress_status}")
    end)
  end

  defp get_registry_progress_status(status, registry_key) do
    cond do
      Map.get(status, :preliminary_results) && Map.has_key?(Map.get(status, :preliminary_results), registry_key) ->
        record_count = length(get_in(status, [:preliminary_results, registry_key, :results]) || [])
        "✓ Completed (#{record_count} records)"

      Map.get(status, :current_registry) &&
          String.downcase(Map.get(status, :current_registry)) =~ Atom.to_string(registry_key) ->
        "🔄 In Progress"

      true ->
        "⏳ Pending"
    end
  end

  defp display_investigation_status(investigation_id, status) do
    IO.puts("""
    ╔══════════════════════════════════════════════════════════════╗
    ║                  INVESTIGATION STATUS                        ║
    ╚══════════════════════════════════════════════════════════════╝

    Investigation ID: #{investigation_id}
    Status: #{format_status(Map.get(status, :status))}
    """)

    if Map.get(status, :current_phase) do
      IO.puts("Current Phase: #{format_phase(Map.get(status, :current_phase))}")
    end

    if Map.get(status, :last_update) do
      Logger.info("Last Update: #{Map.get(status, :last_update)}")
    end

    if Map.get(status, :total_records_found) do
      Logger.info("Total Records Found: #{Map.get(status, :total_records_found)}")
    end

    if Map.get(status, :correlation_strength) do
      Logger.info("Correlation Confidence: #{Map.get(status, :correlation_strength)}%")
    end

    Logger.info("")
  end

  defp display_comprehensive_report(investigation_id, report) do
    IO.puts("""
    ╔══════════════════════════════════════════════════════════════╗
    ║                COMPREHENSIVE INVESTIGATION REPORT            ║
    ╚══════════════════════════════════════════════════════════════╝

    Investigation ID: #{investigation_id}
    Target: #{get_in(report, [:investigation_metadata, :target_name])}
    Completed: #{get_in(report, [:investigation_metadata, :investigation_timestamp])}
    """)

    display_executive_summary(Map.get(report, :executive_summary))
    display_registry_findings_summary(Map.get(report, :registry_findings))
    display_business_network_summary(Map.get(report, :business_network_analysis))
    display_property_portfolio_summary(Map.get(report, :property_portfolio_analysis))
    display_legal_proceedings_summary(Map.get(report, :legal_proceedings_analysis))
    display_family_court_summary(Map.get(report, :family_court_analysis))
    display_correlation_analysis_summary(Map.get(report, :correlation_analysis))
    display_intelligence_insights_summary(Map.get(report, :intelligence_insights))
    display_recommendations_summary(Map.get(report, :recommendations))
    display_data_quality_summary(Map.get(report, :data_quality_assessment))

    IO.puts("""

    ╔══════════════════════════════════════════════════════════════╗
    ║                         REPORT COMPLETE                     ║
    ╚══════════════════════════════════════════════════════════════╝

    This comprehensive report covers all major Czech registries and provides
    detailed analysis suitable for due diligence and risk assessment purposes.

    For technical details and raw data, the complete investigation data
    is stored in the system and can be accessed programmatically.
    """)
  end

  defp display_executive_summary(summary) do
    return_if_nil(summary)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    EXECUTIVE SUMMARY
    ══════════════════════════════════════════════════════════════
    """)

    Logger.info("Target: #{Map.get(summary, :target)}")
    Logger.info("Scope: #{Map.get(summary, :investigation_scope)}")

    if Map.get(summary, :key_findings) do
      findings = Map.get(summary, :key_findings)
      Logger.info("")
      Logger.info("Key Findings:")
      Logger.info("• Total Registry Records: #{Map.get(findings, :total_registry_records)}")
      Logger.info("• High Confidence Matches: #{Map.get(findings, :high_confidence_matches)}")
      Logger.info("• Registries with Findings: #{Map.get(findings, :registries_with_findings)}")
      Logger.info("• Correlation Confidence: #{Map.get(findings, :correlation_confidence)}%")
    end

    if Map.get(summary, :summary_assessment) && not Enum.empty?(Map.get(summary, :summary_assessment)) do
      Logger.info("")
      Logger.info("Assessment:")

      Enum.each(Map.get(summary, :summary_assessment), fn assessment ->
        Logger.info("• #{assessment}")
      end)
    end

    if Map.get(summary, :critical_findings) && not Enum.empty?(Map.get(summary, :critical_findings)) do
      Logger.info("")
      Logger.info("🚨 Critical Findings:")

      Enum.each(Map.get(summary, :critical_findings), fn finding ->
        Logger.info("• #{finding}")
      end)
    end

    if Map.get(summary, :investigation_completeness) do
      completeness = Map.get(summary, :investigation_completeness)
      Logger.info("")
      Logger.info("Investigation Completeness: #{Map.get(completeness, :completeness_percentage)}%")
      Logger.info("Success Rate: #{Map.get(completeness, :success_percentage)}%")
      Logger.info("Assessment: #{Map.get(completeness, :assessment)}")
    end
  end

  defp display_registry_findings_summary(findings) do
    return_if_nil(findings)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    REGISTRY FINDINGS SUMMARY
    ══════════════════════════════════════════════════════════════
    """)

    total_records =
      Enum.reduce(findings, 0, fn {_key, registry_data}, acc ->
        acc + (Map.get(registry_data, :total_found, 0))
      end)

    Logger.info("Total Records Across All Registries: #{total_records}")
    Logger.info("")

    Enum.each(findings, fn {_key, registry_data} ->
      if Map.get(registry_data, :total_found) > 0 do
        Logger.info("#{Map.get(registry_data, :registry)}: #{Map.get(registry_data, :total_found)} records")
      end
    end)
  end

  defp display_business_network_summary(analysis) do
    return_if_nil(analysis)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    BUSINESS NETWORK ANALYSIS
    ══════════════════════════════════════════════════════════════
    """)

    Logger.info("Total Business Entities: #{Map.get(analysis, :total_business_entities)}")

    if Map.get(analysis, :active_entities) do
      Logger.info("Active Entities: #{Map.get(analysis, :active_entities)}")
    end

    if Map.get(analysis, :inactive_entities) do
      Logger.info("Inactive Entities: #{Map.get(analysis, :inactive_entities)}")
    end

    if Map.get(analysis, :entity_types) && map_size(Map.get(analysis, :entity_types)) > 0 do
      Logger.info("")
      Logger.info("Entity Types:")

      Enum.each(Map.get(analysis, :entity_types), fn {type, count} ->
        Logger.info("• #{type}: #{count}")
      end)
    end

    if Map.get(analysis, :business_sectors) && map_size(Map.get(analysis, :business_sectors)) > 0 do
      Logger.info("")
      Logger.info("Business Sectors:")

      Map.get(analysis, :business_sectors)
      |> Enum.take(5)
      |> Enum.each(fn {sector, count} ->
        Logger.info("• #{sector}: #{count}")
      end)
    end
  end

  defp display_property_portfolio_summary(analysis) do
    return_if_nil(analysis)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    PROPERTY PORTFOLIO ANALYSIS
    ══════════════════════════════════════════════════════════════
    """)

    Logger.info("Total Properties: #{Map.get(analysis, :total_properties)}")

    if Map.get(analysis, :property_types) && map_size(Map.get(analysis, :property_types)) > 0 do
      Logger.info("")
      Logger.info("Property Types:")

      Enum.each(Map.get(analysis, :property_types), fn {type, count} ->
        Logger.info("• #{type}: #{count}")
      end)
    end

    if Map.get(analysis, :ownership_shares) do
      shares = Map.get(analysis, :ownership_shares)
      Logger.info("")
      Logger.info("Ownership Distribution:")
      Logger.info("• Full Ownership: #{Map.get(shares, :full_ownership)} properties")
      Logger.info("• Partial Ownership: #{Map.get(shares, :partial_ownership)} properties")

      if Map.get(shares, :average_share) do
        percentage = Float.round(Map.get(shares, :average_share) * 100, 1)
        Logger.info("• Average Ownership Share: #{percentage}%")
      end
    end
  end

  defp display_legal_proceedings_summary(analysis) do
    return_if_nil(analysis)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    LEGAL PROCEEDINGS ANALYSIS
    ══════════════════════════════════════════════════════════════
    """)

    Logger.info("Total Legal Proceedings: #{Map.get(analysis, :total_proceedings)}")

    if Map.get(analysis, :court_proceedings) do
      court = Map.get(analysis, :court_proceedings)
      Logger.info("Court Cases: #{Map.get(court, :total_court_cases)}")

      if Map.get(court, :family_cases) do
        Logger.info("• Family Cases: #{get_in(court, [:family_cases, :count])}")
      end

      if Map.get(court, :civil_cases) do
        Logger.info("• Civil Cases: #{get_in(court, [:civil_cases, :count])}")
      end
    end

    if Map.get(analysis, :insolvency_proceedings) do
      insolvency = Map.get(analysis, :insolvency_proceedings)
      Logger.info("Insolvency Cases: #{Map.get(insolvency, :total_insolvency_cases)}")
    end

    if Map.get(analysis, :legal_risk_assessment) do
      risk = Map.get(analysis, :legal_risk_assessment)
      Logger.info("")
      IO.puts("Legal Risk Level: #{format_risk_level(Map.get(risk, :risk_level))}")

      if Map.get(risk, :risk_factors) && not Enum.empty?(Map.get(risk, :risk_factors)) do
        Logger.info("")
        Logger.info("Risk Factors:")

        Enum.each(Map.get(risk, :risk_factors), fn factor ->
          Logger.info("• #{factor}")
        end)
      end
    end
  end

  defp display_family_court_summary(analysis) do
    return_if_nil(analysis)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    FAMILY COURT ANALYSIS
    ══════════════════════════════════════════════════════════════
    """)

    Logger.info("Total Family Cases: #{Map.get(analysis, :total_family_cases)}")

    if Map.get(analysis, :divorce_analysis) do
      divorce = Map.get(analysis, :divorce_analysis)
      Logger.info("Confirmed Divorces: #{Map.get(divorce, :confirmed_divorces)}")

      if Map.get(divorce, :assessment) do
        Logger.info("Assessment: #{Map.get(divorce, :assessment)}")
      end
    end

    if Map.get(analysis, :pattern_analysis) do
      pattern = Map.get(analysis, :pattern_analysis)

      if Map.get(pattern, :multiple_divorces) do
        Logger.info("Multiple Divorces: ✓ Confirmed")
      end

      if Map.get(pattern, :pattern_assessment) do
        Logger.info("Pattern: #{Map.get(pattern, :pattern_assessment)}")
      end
    end
  end

  defp display_correlation_analysis_summary(analysis) do
    return_if_nil(analysis)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    CORRELATION ANALYSIS
    ══════════════════════════════════════════════════════════════
    """)

    Logger.info("Overall Confidence: #{Map.get(analysis, :overall_confidence)}%")
    Logger.info("Registries Searched: #{Map.get(analysis, :total_registries_searched)}")
    Logger.info("Total Records Found: #{Map.get(analysis, :total_records_found)}")

    if Map.get(analysis, :name_correlations) do
      name_corr = Map.get(analysis, :name_correlations)
      Logger.info("")
      Logger.info("Name Correlation:")
      Logger.info("• Significant Matches: #{Map.get(name_corr, :significant_matches)}")
    end

    if Map.get(analysis, :address_correlations) do
      addr_corr = Map.get(analysis, :address_correlations)
      Logger.info("• Shared Addresses: #{Map.get(addr_corr, :shared_addresses)}")
    end
  end

  defp display_intelligence_insights_summary(insights) do
    return_if_nil(insights)

    if insights != [] do
      IO.puts("""

      ══════════════════════════════════════════════════════════════
      INTELLIGENCE INSIGHTS
      ══════════════════════════════════════════════════════════════
      """)

      Enum.each(insights, fn insight ->
        IO.puts("#{format_insight_icon(Map.get(insight, :relevance))} #{Map.get(insight, :finding)}")

        if Map.get(insight, :details) do
          Logger.info("   #{Map.get(insight, :details)}")
        end

        Logger.info("")
      end)
    end
  end

  defp display_recommendations_summary(recommendations) do
    return_if_nil(recommendations)

    if recommendations != [] do
      IO.puts("""

      ══════════════════════════════════════════════════════════════
      RECOMMENDATIONS
      ══════════════════════════════════════════════════════════════
      """)

      # Group by priority
      high_priority = Enum.filter(recommendations, &(Map.get(&1, :priority) == :high))
      medium_priority = Enum.filter(recommendations, &(Map.get(&1, :priority) == :medium))
      low_priority = Enum.filter(recommendations, &(Map.get(&1, :priority) == :low))

      if high_priority != [] do
        Logger.info("🔴 HIGH PRIORITY:")

        Enum.each(high_priority, fn rec ->
          Logger.info("• #{Map.get(rec, :recommendation)}")

          if Map.get(rec, :rationale) do
            Logger.info("  Rationale: #{Map.get(rec, :rationale)}")
          end
        end)

        Logger.info("")
      end

      if medium_priority != [] do
        Logger.info("🟡 MEDIUM PRIORITY:")

        Enum.each(medium_priority, fn rec ->
          Logger.info("• #{Map.get(rec, :recommendation)}")
        end)

        Logger.info("")
      end

      if low_priority != [] do
        Logger.info("🟢 LOW PRIORITY:")

        Enum.each(low_priority, fn rec ->
          Logger.info("• #{Map.get(rec, :recommendation)}")
        end)
      end
    end
  end

  defp display_data_quality_summary(assessment) do
    return_if_nil(assessment)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    DATA QUALITY ASSESSMENT
    ══════════════════════════════════════════════════════════════
    """)

    IO.puts("Overall Quality: #{format_quality_level(Map.get(assessment, :overall_quality))}")

    if Map.get(assessment, :registry_coverage) do
      coverage = Map.get(assessment, :registry_coverage)
      Logger.info("Registry Coverage: #{Map.get(coverage, :coverage_percentage)}%")
    end

    if Map.get(assessment, :correlation_quality) do
      corr_quality = Map.get(assessment, :correlation_quality)
      Logger.info("Correlation Quality: #{Map.get(corr_quality, :quality_assessment)}")
    end

    if Map.get(assessment, :data_completeness) do
      completeness = Map.get(assessment, :data_completeness)
      Logger.info("Data Completeness: #{Map.get(completeness, :completeness_assessment)}")
    end
  end

  defp display_investigation_summary(investigation_id, status) do
    "#{String.slice(investigation_id, 0, 20)}... | #{format_status(Map.get(status, :status))} | #{Map.get(status, :last_update, "Unknown")}"
  end

  # Utility Functions

  # Memory Safety: Valid investigation option keys
  @valid_investigation_options ~w(
    target format output verbose debug timeout max_results
    registry registries include exclude depth scope
  )a

  defp parse_investigation_options(opts) do
    # Parse command line options for investigation
    # For now, return empty map - can be extended later
    Enum.reduce(opts, %{}, fn opt, acc ->
      case String.split(opt, "=") do
        [key, value] ->
          key_atom = safe_option_key(key)
          if key_atom, do: Map.put(acc, key_atom, value), else: acc

        _ ->
          acc
      end
    end)
  end

  # Memory Safety: Safe option key conversion with whitelist
  defp safe_option_key(key) when is_binary(key) do
    normalized = String.downcase(key)

    Enum.find(@valid_investigation_options, fn valid_atom ->
      Atom.to_string(valid_atom) == normalized
    end)
  end

  defp get_all_investigations do
    # This would need to be implemented to scan ETS for all investigation records
    # For now, return empty list
    []
  end

  defp count_preliminary_records(preliminary_results) do
    Enum.reduce(preliminary_results, 0, fn {_key, registry_data}, acc ->
      acc + length(Map.get(registry_data, :results, []))
    end)
  end

  defp clear_screen do
    # Clear screen for real-time updates
    IO.write("\e[H\e[2J")
  end

  defp format_status(status) do
    case status do
      :in_progress -> "🔄 IN PROGRESS"
      :completed -> "✅ COMPLETED"
      :failed -> "❌ FAILED"
      :partial_results -> "🔶 PARTIAL RESULTS"
      _ -> "❓ UNKNOWN"
    end
  end

  defp format_phase(phase) do
    case phase do
      :search_strategy_analysis -> "Analyzing search strategies"
      :high_priority_registries_complete -> "High priority registries completed"
      :intelligence_report_ready -> "Intelligence report ready"
      phase_string when is_binary(phase_string) -> phase_string
      _ -> "Unknown phase"
    end
  end

  defp format_risk_level(risk_level) do
    case risk_level do
      :high -> "🔴 HIGH RISK"
      :medium -> "🟡 MEDIUM RISK"
      :low -> "🟢 LOW RISK"
      :minimal -> "⚪ MINIMAL RISK"
      _ -> "❓ UNKNOWN"
    end
  end

  defp format_quality_level(quality_level) do
    case quality_level do
      :excellent -> "🟢 EXCELLENT"
      :good -> "🟡 GOOD"
      :adequate -> "🟠 ADEQUATE"
      :limited -> "🔴 LIMITED"
      :insufficient -> "❌ INSUFFICIENT"
      _ -> "❓ UNKNOWN"
    end
  end

  defp format_insight_icon(relevance) do
    case relevance do
      :critical -> "🚨"
      :high -> "🔴"
      :medium -> "🟡"
      :low -> "🟢"
      _ -> "ℹ️"
    end
  end

  defp return_if_nil(data) do
    if is_nil(data) do
      Logger.info("No data available for this section.")
      :return
    end
  end

  defp show_help do
    IO.puts("""
    ╔══════════════════════════════════════════════════════════════╗
    ║          CZECH REGISTRY INVESTIGATION SYSTEM - HELP          ║
    ╚══════════════════════════════════════════════════════════════╝

    USAGE:
    ------

    Investigate a target:
      mix czech_registry.investigate "Zdenek Svoboda"
      mix czech_registry.investigate "Target Name" --option=value

    Check investigation status:
      mix czech_registry.status <investigation_id>

    View investigation report:
      mix czech_registry.report <investigation_id>

    List all investigations:
      mix czech_registry.list

    Show this help:
      mix czech_registry.help

    INVESTIGATION OPTIONS:
    ----------------------

    --verbose=true         Enable verbose logging
    --max_retries=5        Set maximum retry attempts
    --delay=2000          Set delay between requests (ms)

    REGISTRIES SEARCHED:
    --------------------

    🏢 ARES Business Registry         (Company information)
    ⚖️ Commercial Register            (Legal entity details)
    🏠 Property Registry (ČÚZK)       (Real estate ownership)
    📋 Insolvency Registry            (Bankruptcy proceedings)
    🏛️ Court Registry System          (Legal proceedings)
    📊 Czech Statistical Office       (Economic data)
    👔 Professional Registries        (Professional licenses)

    FEATURES:
    ---------

    • Real-time progress monitoring
    • Cross-registry correlation analysis
    • Comprehensive due diligence reporting
    • Family court proceeding analysis
    • Business network mapping
    • Financial risk assessment
    • Property portfolio analysis
    • AI-powered intelligence insights

    For more information, visit:
    https://github.com/korczis/prismatic-platform
    """)
  end
end
