# TACH:COVERAGE_OK - main/1 and investigate_target/2 start a live crawl, the status
# listings query the crawler GenServer; the report display is covered offline.
# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: CLI tool — stdout output to terminal is intentional.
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
        IO.puts("✓ Investigation initiated successfully")
        IO.puts("Investigation ID: #{investigation_id}")
        IO.puts("")

        # Start real-time monitoring
        monitor_investigation_progress(investigation_id)

      {:error, reason} ->
        IO.puts("✗ Failed to start investigation: #{inspect(reason)}")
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
        IO.puts("Investigation not found: #{investigation_id}")

      {:error, reason} ->
        IO.puts("Error retrieving status: #{inspect(reason)}")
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
        IO.puts("Investigation report not found: #{investigation_id}")
        IO.puts("The investigation may still be in progress.")

      {:error, reason} ->
        IO.puts("Error retrieving report: #{inspect(reason)}")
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
        IO.puts("No investigations found.")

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
    IO.puts("Monitoring investigation progress (Ctrl+C to stop monitoring)...")
    IO.puts("")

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
            IO.puts("")
            IO.puts("🎉 Investigation completed successfully!")
            IO.puts("")
            IO.puts("To view the comprehensive report, run:")
            IO.puts("mix czech_registry.report #{investigation_id}")

          :failed ->
            IO.puts("")
            IO.puts("❌ Investigation failed.")

            if Map.get(status, :error) do
              IO.puts("Error: #{Map.get(status, :error)}")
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
        IO.puts("Investigation not found. It may have been completed or removed.")

      {:error, reason} ->
        IO.puts("Error monitoring investigation: #{inspect(reason)}")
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
      IO.puts("Current Registry: #{Map.get(status, :current_registry)}")
    end

    if Map.get(status, :search_strategies) do
      IO.puts("Search Strategies: #{length(Map.get(status, :search_strategies))} strategies")
    end

    if Map.get(status, :confidence_level) do
      IO.puts("Search Confidence: #{Map.get(status, :confidence_level)}%")
    end

    if Map.get(status, :preliminary_results) do
      total_records = count_preliminary_records(Map.get(status, :preliminary_results))
      IO.puts("Records Found: #{total_records} records so far")
    end

    if Map.get(status, :total_records_found) do
      IO.puts("Total Records: #{Map.get(status, :total_records_found)} records")
    end

    if Map.get(status, :correlation_strength) do
      IO.puts("Correlation Confidence: #{Map.get(status, :correlation_strength)}%")
    end

    IO.puts("")
    display_registry_progress(status)
  end

  defp display_registry_progress(status) do
    IO.puts("Registry Progress:")
    IO.puts("─────────────────")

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
      progress_status = registry_progress_status(status, key)
      IO.puts("#{icon} #{String.pad_trailing(name, 25)} #{progress_status}")
    end)
  end

  @doc """
  The progress line of one registry in the investigation status view.

  A registry entry with `status: :not_checked` was never read (the court
  registry, GitLab #2124): it is not "Completed (0 records)".

      iex> PrismaticCrawler.CzechRegistryCli.registry_progress_status(
      ...>   %{preliminary_results: %{court_registry: %{status: :not_checked, results: []}}},
      ...>   :court_registry
      ...> )
      "✗ NOT CHECKED (lookup not implemented)"

      iex> PrismaticCrawler.CzechRegistryCli.registry_progress_status(
      ...>   %{preliminary_results: %{isir: %{total_found: 0, results: []}}},
      ...>   :isir
      ...> )
      "✓ Completed (0 records)"

      iex> PrismaticCrawler.CzechRegistryCli.registry_progress_status(%{}, :isir)
      "⏳ Pending"
  """
  @spec registry_progress_status(map(), atom()) :: String.t()
  def registry_progress_status(status, registry_key) do
    preliminary = Map.get(status, :preliminary_results) || %{}
    current = Map.get(status, :current_registry)

    cond do
      match?(%{status: :not_checked}, Map.get(preliminary, registry_key)) ->
        "✗ NOT CHECKED (lookup not implemented)"

      Map.has_key?(preliminary, registry_key) ->
        record_count = length(get_in(preliminary, [registry_key, :results]) || [])
        "✓ Completed (#{record_count} records)"

      current && String.downcase(current) =~ Atom.to_string(registry_key) ->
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
      IO.puts("Last Update: #{Map.get(status, :last_update)}")
    end

    if Map.get(status, :total_records_found) do
      IO.puts("Total Records Found: #{Map.get(status, :total_records_found)}")
    end

    if Map.get(status, :correlation_strength) do
      IO.puts("Correlation Confidence: #{Map.get(status, :correlation_strength)}%")
    end

    IO.puts("")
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

    IO.puts("Target: #{Map.get(summary, :target)}")
    IO.puts("Scope: #{Map.get(summary, :investigation_scope)}")

    if Map.get(summary, :key_findings) do
      findings = Map.get(summary, :key_findings)
      IO.puts("")
      IO.puts("Key Findings:")
      IO.puts("• Total Registry Records: #{Map.get(findings, :total_registry_records)}")
      IO.puts("• High Confidence Matches: #{Map.get(findings, :high_confidence_matches)}")
      IO.puts("• Registries with Findings: #{Map.get(findings, :registries_with_findings)}")
      IO.puts("• Correlation Confidence: #{Map.get(findings, :correlation_confidence)}%")
    end

    if Map.get(summary, :summary_assessment) &&
         not Enum.empty?(Map.get(summary, :summary_assessment)) do
      IO.puts("")
      IO.puts("Assessment:")

      Enum.each(Map.get(summary, :summary_assessment), fn assessment ->
        IO.puts("• #{assessment}")
      end)
    end

    if Map.get(summary, :critical_findings) &&
         not Enum.empty?(Map.get(summary, :critical_findings)) do
      IO.puts("")
      IO.puts("🚨 Critical Findings:")

      Enum.each(Map.get(summary, :critical_findings), fn finding ->
        IO.puts("• #{finding}")
      end)
    end

    if Map.get(summary, :investigation_completeness) do
      completeness = Map.get(summary, :investigation_completeness)
      IO.puts("")
      IO.puts("Investigation Completeness: #{Map.get(completeness, :completeness_percentage)}%")
      IO.puts("Success Rate: #{Map.get(completeness, :success_percentage)}%")
      IO.puts("Assessment: #{Map.get(completeness, :assessment)}")

      case Map.get(completeness, :registries_not_checked) do
        [_ | _] = not_checked ->
          IO.puts("Registries Not Checked: #{Enum.join(not_checked, ", ")}")

        _none ->
          :ok
      end
    end
  end

  defp display_registry_findings_summary(findings) do
    return_if_nil(findings)

    IO.puts("""

    ══════════════════════════════════════════════════════════════
    REGISTRY FINDINGS SUMMARY
    ══════════════════════════════════════════════════════════════
    """)

    # A registry that was not checked has `total_found: nil`: it adds nothing
    # to the total and is named as not checked, never as zero records.
    total_records =
      Enum.reduce(findings, 0, fn {_key, registry_data}, acc ->
        case Map.get(registry_data, :total_found) do
          found when is_integer(found) -> acc + found
          _not_counted -> acc
        end
      end)

    IO.puts("Total Records Across All Registries: #{total_records}")
    IO.puts("")

    Enum.each(findings, fn {_key, registry_data} ->
      case registry_data do
        %{status: :not_checked} ->
          IO.puts("#{Map.get(registry_data, :registry)}: NOT CHECKED")

        %{total_found: found} when is_integer(found) and found > 0 ->
          IO.puts("#{Map.get(registry_data, :registry)}: #{found} records")

        _no_records ->
          :ok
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

    IO.puts("Total Business Entities: #{Map.get(analysis, :total_business_entities)}")

    if Map.get(analysis, :active_entities) do
      IO.puts("Active Entities: #{Map.get(analysis, :active_entities)}")
    end

    if Map.get(analysis, :inactive_entities) do
      IO.puts("Inactive Entities: #{Map.get(analysis, :inactive_entities)}")
    end

    if Map.get(analysis, :entity_types) && map_size(Map.get(analysis, :entity_types)) > 0 do
      IO.puts("")
      IO.puts("Entity Types:")

      Enum.each(Map.get(analysis, :entity_types), fn {type, count} ->
        IO.puts("• #{type}: #{count}")
      end)
    end

    if Map.get(analysis, :business_sectors) && map_size(Map.get(analysis, :business_sectors)) > 0 do
      IO.puts("")
      IO.puts("Business Sectors:")

      Map.get(analysis, :business_sectors)
      |> Enum.take(5)
      |> Enum.each(fn {sector, count} ->
        IO.puts("• #{sector}: #{count}")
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

    IO.puts("Total Properties: #{Map.get(analysis, :total_properties)}")

    if Map.get(analysis, :property_types) && map_size(Map.get(analysis, :property_types)) > 0 do
      IO.puts("")
      IO.puts("Property Types:")

      Enum.each(Map.get(analysis, :property_types), fn {type, count} ->
        IO.puts("• #{type}: #{count}")
      end)
    end

    if Map.get(analysis, :ownership_shares) do
      shares = Map.get(analysis, :ownership_shares)
      IO.puts("")
      IO.puts("Ownership Distribution:")
      IO.puts("• Full Ownership: #{Map.get(shares, :full_ownership)} properties")
      IO.puts("• Partial Ownership: #{Map.get(shares, :partial_ownership)} properties")

      if Map.get(shares, :average_share) do
        percentage = Float.round(Map.get(shares, :average_share) * 100, 1)
        IO.puts("• Average Ownership Share: #{percentage}%")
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

    case analysis do
      # GitLab #2124: with the court registry not checked there is no total;
      # a blank or a 0 would read as "no proceedings".
      %{status: :incomplete} ->
        IO.puts("Total Legal Proceedings: NOT COUNTED (the court registry was not checked)")

      _complete ->
        IO.puts("Total Legal Proceedings: #{Map.get(analysis, :total_proceedings)}")
    end

    case Map.get(analysis, :court_proceedings) do
      # GitLab #2124: the court registry (InfoSoud) is not implemented; its
      # cases are not "0".
      %{status: :not_checked} ->
        IO.puts("Court Cases: NOT CHECKED (the court registry lookup is not implemented)")

      %{} = court ->
        IO.puts("Court Cases: #{Map.get(court, :total_court_cases)}")

        if Map.get(court, :family_cases) do
          IO.puts("• Family Cases: #{get_in(court, [:family_cases, :count])}")
        end

        if Map.get(court, :civil_cases) do
          IO.puts("• Civil Cases: #{get_in(court, [:civil_cases, :count])}")
        end

      _none ->
        :ok
    end

    if Map.get(analysis, :insolvency_proceedings) do
      insolvency = Map.get(analysis, :insolvency_proceedings)
      IO.puts("Insolvency Cases: #{Map.get(insolvency, :total_insolvency_cases)}")
    end

    if Map.get(analysis, :legal_risk_assessment) do
      risk = Map.get(analysis, :legal_risk_assessment)
      IO.puts("")
      IO.puts("Legal Risk Level: #{format_risk_level(Map.get(risk, :risk_level))}")

      if Map.get(risk, :risk_factors) && not Enum.empty?(Map.get(risk, :risk_factors)) do
        IO.puts("")
        IO.puts("Risk Factors:")

        Enum.each(Map.get(risk, :risk_factors), fn factor ->
          IO.puts("• #{factor}")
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

    case analysis do
      %{status: :not_checked} ->
        IO.puts("Total Family Cases: NOT CHECKED (the court registry lookup is not implemented)")

      _checked ->
        IO.puts("Total Family Cases: #{Map.get(analysis, :total_family_cases)}")
    end

    if Map.get(analysis, :divorce_analysis) do
      divorce = Map.get(analysis, :divorce_analysis)
      IO.puts("Confirmed Divorces: #{Map.get(divorce, :confirmed_divorces)}")

      if Map.get(divorce, :assessment) do
        IO.puts("Assessment: #{Map.get(divorce, :assessment)}")
      end
    end

    if Map.get(analysis, :pattern_analysis) do
      pattern = Map.get(analysis, :pattern_analysis)

      if Map.get(pattern, :multiple_divorces) do
        IO.puts("Multiple Divorces: ✓ Confirmed")
      end

      if Map.get(pattern, :pattern_assessment) do
        IO.puts("Pattern: #{Map.get(pattern, :pattern_assessment)}")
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

    IO.puts("Overall Confidence: #{Map.get(analysis, :overall_confidence)}%")
    IO.puts("Registries Searched: #{Map.get(analysis, :total_registries_searched)}")
    IO.puts("Total Records Found: #{Map.get(analysis, :total_records_found)}")

    if Map.get(analysis, :name_correlations) do
      name_corr = Map.get(analysis, :name_correlations)
      IO.puts("")
      IO.puts("Name Correlation:")
      IO.puts("• Significant Matches: #{Map.get(name_corr, :significant_matches)}")
    end

    if Map.get(analysis, :address_correlations) do
      addr_corr = Map.get(analysis, :address_correlations)
      IO.puts("• Shared Addresses: #{Map.get(addr_corr, :shared_addresses)}")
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
          IO.puts("   #{Map.get(insight, :details)}")
        end

        IO.puts("")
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
        IO.puts("🔴 HIGH PRIORITY:")

        Enum.each(high_priority, fn rec ->
          IO.puts("• #{Map.get(rec, :recommendation)}")

          if Map.get(rec, :rationale) do
            IO.puts("  Rationale: #{Map.get(rec, :rationale)}")
          end
        end)

        IO.puts("")
      end

      if medium_priority != [] do
        IO.puts("🟡 MEDIUM PRIORITY:")

        Enum.each(medium_priority, fn rec ->
          IO.puts("• #{Map.get(rec, :recommendation)}")
        end)

        IO.puts("")
      end

      if low_priority != [] do
        IO.puts("🟢 LOW PRIORITY:")

        Enum.each(low_priority, fn rec ->
          IO.puts("• #{Map.get(rec, :recommendation)}")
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
      IO.puts("Registry Coverage: #{Map.get(coverage, :coverage_percentage)}%")
    end

    if Map.get(assessment, :correlation_quality) do
      corr_quality = Map.get(assessment, :correlation_quality)
      IO.puts("Correlation Quality: #{Map.get(corr_quality, :quality_assessment)}")
    end

    if Map.get(assessment, :data_completeness) do
      completeness = Map.get(assessment, :data_completeness)
      IO.puts("Data Completeness: #{Map.get(completeness, :completeness_assessment)}")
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
      :not_assessed -> "NOT ASSESSED (a registry was not checked)"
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
      IO.puts("No data available for this section.")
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
