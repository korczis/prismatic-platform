defmodule Prismatic.OSINT.PersonInvestigationOrchestrator do
  @moduledoc """
  Orchestrates comprehensive person investigation by coordinating all data collectors.

  This module serves as the main entry point for Czech person OSINT investigations,
  particularly focused on political figures and public persons.

  ## Example Usage

      # Start investigation on Tomio Okamura
      {:ok, profile} = PersonInvestigationOrchestrator.start_investigation("Tomio Okamura - SPD")

      # Generate comprehensive report
      report = PersonInvestigationOrchestrator.generate_report(profile)

      # Start monitoring for changes
      PersonInvestigationOrchestrator.start_monitoring(profile.id)
  """

  require Logger
  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.Repo
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  @doc """
  Start a comprehensive OSINT investigation on a person.

  Creates or retrieves person profile and kicks off all data collectors in parallel.

  ## Parameters

    - `name` - Full name of person, optionally with party affiliation (e.g., "Tomio Okamura - SPD")
    - `opts` - Options for investigation depth and parameters

  ## Options

    - `:operation_profile` - Investigation depth (:quick, :standard, :comprehensive, :deep)
    - `:created_by` - UUID of user starting investigation
    - `:political_party` - Override detected political party
    - `:priority` - Investigation priority (:low, :normal, :high, :critical)

  ## Returns

    - `{:ok, profile}` - Successfully started investigation
    - `{:error, reason}` - Failed to start investigation

  ## Examples

      iex> start_investigation("Tomio Okamura - SPD")
      {:ok, %PersonProfile{full_name: "Tomio Okamura", political_party: "SPD"}}

      iex> start_investigation("Andrej Babiš", operation_profile: :comprehensive)
      {:ok, %PersonProfile{full_name: "Andrej Babiš"}}
  """
  @spec start_investigation(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_investigation(person_name, opts \\ []) when is_binary(person_name) do
    Logger.info("Starting investigation: #{person_name}")
    start_time = System.monotonic_time(:millisecond)

    with {:ok, profile} <- create_or_get_profile(person_name, opts),
         {:ok, investigation} <- create_investigation_record(profile, opts),
         :ok <- emit_investigation_enqueued(investigation, profile, opts),
         :ok <- broadcast_investigation_started(profile, investigation),
         :ok <- run_collectors(profile, investigation, opts) do
      duration_ms = System.monotonic_time(:millisecond) - start_time
      emit_investigation_finished(investigation, profile, duration_ms, :ok)
      Logger.info("Investigation started successfully for #{profile.full_name}")
      {:ok, Repo.reload(profile)}
    else
      {:error, reason} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time
        emit_investigation_failed(person_name, reason, duration_ms, opts)
        Logger.error("Investigation failed for #{person_name}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Create or retrieve person profile.

  Parses name to extract political party affiliation if present.
  """
  @spec create_or_get_profile(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_or_get_profile(name, opts) do
    case Repo.get_by(PersonProfile, full_name: name) do
      nil ->
        parsed_name = PersonProfile.parse_name(name)

        attrs =
          parsed_name
          |> Map.merge(Map.new(opts))
          |> Map.put(:investigation_status, "active")

        %PersonProfile{}
        |> PersonProfile.changeset(attrs)
        |> Repo.insert()

      existing ->
        {:ok, existing}
    end
  end

  @doc """
  Create investigation record linked to person profile.
  """
  @spec create_investigation_record(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_investigation_record(profile, opts) do
    operation_profile = Keyword.get(opts, :operation_profile, :comprehensive)
    priority = Keyword.get(opts, :priority, :normal)

    %Investigation{}
    |> Investigation.changeset(%{
      target_type: :person,
      target_value: profile.full_name,
      operation_profile: operation_profile,
      priority: priority,
      metadata: %{
        person_id: profile.id,
        person_name: profile.full_name,
        political_party: profile.political_party
      }
    })
    |> Repo.insert()
  end

  @doc """
  Run all data collectors in parallel.

  Collectors will fetch data from:
  - Czech Commercial Register (ARES)
  - Justice.cz (court cases)
  - ČÚZK (property ownership)
  - Czech media sources
  - Parliamentary records
  - Financial declarations
  """
  @spec run_collectors(term(), term(), term()) :: term()
  def run_collectors(profile, investigation, opts) do
    operation_profile = Keyword.get(opts, :operation_profile, :comprehensive)
    collectors = get_collectors_for_profile(operation_profile)

    Logger.info("Running #{Enum.count(collectors)} collectors for #{profile.full_name}")

    # Emit step_started for collectors phase
    emit_collectors_started(investigation, profile, collectors)

    # Run collectors in parallel with proper error handling
    tasks =
      Enum.map(collectors, fn collector_module ->
        Task.async(fn ->
          try do
            Logger.debug("Starting collector: #{inspect(collector_module)}")
            # Emit individual collector step_started
            emit_collector_started(investigation, profile, collector_module)

            result = collector_module.collect(profile)

            # Emit individual collector step_finished
            emit_collector_finished(investigation, profile, collector_module, result)
            Logger.debug("Collector completed: #{inspect(collector_module)}")
            {:ok, collector_module, result}
          rescue
            error ->
              # Emit individual collector step_failed
              emit_collector_failed(investigation, profile, collector_module, error)

              Logger.error(
                "Collector #{inspect(collector_module)} failed: #{Exception.message(error)}"
              )

              {:error, collector_module, error}
          end
        end)
      end)

    # Wait for all collectors with timeout
    results =
      Task.await_many(tasks, :timer.minutes(10))
      |> Enum.map(fn
        {:ok, module, result} -> {:ok, module, result}
        {:error, module, error} -> {:error, module, error}
      end)

    # Log summary
    successful = Enum.count(results, fn {status, _, _} -> status == :ok end)
    failed = Enum.count(results, fn {status, _, _} -> status == :error end)

    Logger.info(
      "Collectors finished for #{profile.full_name}: #{successful} successful, #{failed} failed"
    )

    # Emit step_finished for collectors phase
    emit_collectors_finished(investigation, profile, successful, failed)

    :ok
  end

  defp get_collectors_for_profile(:quick) do
    [
      Prismatic.OSINT.Collectors.CzechCommercialRegister,
      Prismatic.OSINT.Collectors.CzechCourtCases
    ]
  end

  defp get_collectors_for_profile(:standard) do
    [
      Prismatic.OSINT.Collectors.CzechCommercialRegister,
      Prismatic.OSINT.Collectors.CzechCourtCases,
      Prismatic.OSINT.Collectors.CzechPropertyRegister,
      Prismatic.OSINT.Collectors.CzechMediaMonitor
    ]
  end

  defp get_collectors_for_profile(:comprehensive) do
    [
      Prismatic.OSINT.Collectors.CzechCommercialRegister,
      Prismatic.OSINT.Collectors.CzechCourtCases,
      Prismatic.OSINT.Collectors.CzechPropertyRegister,
      Prismatic.OSINT.Collectors.CzechMediaMonitor,
      Prismatic.OSINT.Collectors.CzechPoliticalActivities,
      Prismatic.OSINT.Collectors.CzechFinancialDeclarations
    ]
  end

  defp get_collectors_for_profile(:deep) do
    get_collectors_for_profile(:comprehensive) ++
      [
        Prismatic.OSINT.Collectors.CzechSocialMedia,
        Prismatic.OSINT.Collectors.CzechPropertyValuation,
        Prismatic.OSINT.Collectors.CzechBusinessNetwork
      ]
  end

  @doc """
  Generate comprehensive investigation report.

  Loads all associated data and generates:
  - Profile summary
  - Timeline of events
  - Network graph
  - Risk assessment
  - Recommendations

  ## Returns

  Map with keys:
    - `:profile` - Complete person profile with all associations
    - `:summary` - High-level summary statistics
    - `:timeline` - Chronological event timeline
    - `:network` - Relationship network graph (Cytoscape.js format)
    - `:risk_assessment` - Risk analysis
    - `:recommendations` - Investigation recommendations
  """
  @spec generate_report(term()) :: term()
  def generate_report(%PersonProfile{} = profile) do
    Logger.info("Generating report for #{profile.full_name}")

    profile =
      Repo.preload(profile, [
        :business_connections,
        :property_ownerships,
        :court_involvements,
        :media_mentions,
        :political_activities,
        :financial_declarations,
        :timeline_events,
        :evidence,
        :related_persons,
        :alerts
      ])

    %{
      profile: profile,
      summary: generate_summary(profile),
      timeline: generate_timeline(profile),
      network: generate_network_graph(profile),
      risk_assessment: assess_risk(profile),
      recommendations: generate_recommendations(profile),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_summary(profile) do
    %{
      name: profile.full_name,
      political_affiliation: profile.political_party,
      political_position: profile.political_position,
      business_connections: Enum.count(profile.business_connections),
      property_holdings: Enum.count(profile.property_ownerships),
      court_cases: Enum.count(profile.court_involvements),
      media_mentions: Enum.count(profile.media_mentions),
      political_activities: Enum.count(profile.political_activities),
      financial_declarations: Enum.count(profile.financial_declarations),
      overall_risk: profile.risk_score,
      confidence: profile.confidence_score,
      investigation_status: profile.investigation_status
    }
  end

  defp generate_timeline(profile) do
    profile.timeline_events
    |> Enum.sort_by(& &1.event_date, {:desc, Date})
    |> Enum.take(100)
  end

  defp generate_network_graph(profile) do
    # Generate Cytoscape.js compatible graph
    nodes = [
      %{
        data: %{
          id: profile.id,
          label: profile.full_name,
          type: "person",
          party: profile.political_party
        }
      }
    ]

    # Add business connections as nodes
    business_nodes =
      Enum.map(profile.business_connections, fn conn ->
        %{
          data: %{
            id: "company_#{conn.company_ico}",
            label: conn.company_name,
            type: "company",
            ico: conn.company_ico
          }
        }
      end)

    business_edges =
      Enum.map(profile.business_connections, fn conn ->
        %{
          data: %{
            id: "edge_#{profile.id}_#{conn.company_ico}",
            source: profile.id,
            target: "company_#{conn.company_ico}",
            label: conn.position_type,
            relationship: "business"
          }
        }
      end)

    # Add related persons
    related_nodes =
      Enum.map(profile.related_persons, fn person ->
        %{
          data: %{
            id: person.id,
            label: person.full_name,
            type: "person",
            party: person.political_party
          }
        }
      end)

    %{
      nodes: nodes ++ business_nodes ++ related_nodes,
      edges: business_edges
    }
  end

  defp assess_risk(profile) do
    court_risk = calculate_court_risk(profile.court_involvements)
    financial_risk = calculate_financial_risk(profile.financial_declarations)
    media_risk = calculate_media_risk(profile.media_mentions)

    %{
      court_cases_risk: court_risk,
      financial_risk: financial_risk,
      media_sentiment_risk: media_risk,
      overall_risk: profile.risk_score,
      risk_level: classify_risk_level(profile.risk_score),
      risk_factors: identify_risk_factors(profile)
    }
  end

  defp calculate_court_risk(court_cases) do
    case Enum.count(court_cases) do
      0 -> 0
      n when n <= 2 -> 25
      n when n <= 5 -> 50
      n when n <= 10 -> 75
      _ -> 100
    end
  end

  defp calculate_financial_risk(declarations) do
    # Check for anomalies and suspicious patterns
    anomaly_count =
      Enum.count(declarations, fn d ->
        (d.anomaly_flags || []) != []
      end)

    case anomaly_count do
      0 -> 0
      n when n <= 1 -> 30
      n when n <= 3 -> 60
      _ -> 90
    end
  end

  defp calculate_media_risk(mentions) do
    negative_count =
      Enum.count(mentions, fn m ->
        m.sentiment == "negative"
      end)

    total = Enum.count(mentions)

    if total == 0 do
      0
    else
      round(negative_count / total * 100)
    end
  end

  defp classify_risk_level(score) when score < 25, do: :low
  defp classify_risk_level(score) when score < 50, do: :moderate
  defp classify_risk_level(score) when score < 75, do: :high
  defp classify_risk_level(_score), do: :critical

  defp identify_risk_factors(profile) do
    []
    |> maybe_add_risk_factor(
      Enum.any?(profile.court_involvements),
      "Active or past court case involvement"
    )
    |> maybe_add_risk_factor(
      Enum.count(profile.business_connections) > 10,
      "Extensive business connections requiring deeper investigation"
    )
    |> maybe_add_risk_factor(
      Enum.any?(profile.financial_declarations, fn d -> Enum.any?(d.anomaly_flags || []) end),
      "Financial declaration anomalies detected"
    )
  end

  defp maybe_add_risk_factor(factors, true, factor), do: [factor | factors]
  defp maybe_add_risk_factor(factors, false, _factor), do: factors

  defp generate_recommendations(profile) do
    []
    |> maybe_add_recommendation(
      Enum.any?(profile.court_involvements),
      "Conduct detailed review of court case involvement and outcomes"
    )
    |> maybe_add_recommendation(
      profile.risk_score > 70,
      "High risk score detected - assign to senior investigator for review"
    )
    |> maybe_add_recommendation(
      Enum.count(profile.business_connections) > 15,
      "Map complete business network with ownership percentages"
    )
    |> maybe_add_recommendation(
      Enum.count(profile.property_ownerships) > 5,
      "Verify property valuations and acquisition methods"
    )
    |> maybe_add_recommendation(
      Enum.any?(profile.financial_declarations, fn d ->
        d.net_worth && d.net_worth > 10_000_000
      end),
      "Review high-value asset declarations for accuracy"
    )
  end

  defp maybe_add_recommendation(recs, true, rec), do: [rec | recs]
  defp maybe_add_recommendation(recs, false, _rec), do: recs

  @doc """
  Start continuous monitoring of person profile.

  Sets up periodic checks for:
  - New court cases
  - Media mentions
  - Property changes
  - Business connection updates
  """
  @spec start_monitoring(term()) :: {:ok, pid()} | {:error, term()}
  def start_monitoring(profile_id) when is_binary(profile_id) do
    # This would typically set up a GenServer or periodic job
    # For now, just log the intent
    Logger.info("Starting monitoring for profile #{profile_id}")
    :ok
  end

  defp broadcast_investigation_started(profile, investigation) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "investigations",
      {:investigation_started, %{profile_id: profile.id, investigation_id: investigation.id}}
    )

    :ok
  end

  @doc """
  Export investigation report to JSON file.
  """
  @spec export_report(term(), term()) :: term()
  def export_report(profile, output_path) do
    report = generate_report(profile)

    json =
      Jason.encode!(report, pretty: true)

    File.write!(output_path, json)
    Logger.info("Report exported to #{output_path}")
    {:ok, output_path}
  end

  # Mycelial Event Emission Functions

  defp emit_investigation_enqueued(investigation, profile, opts) do
    RuntimeAdapter.step_enqueued(
      investigation.id,
      investigation.id,
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}",
      %{
        person_name: profile.full_name,
        person_id: profile.id,
        political_party: profile.political_party,
        operation_profile: Keyword.get(opts, :operation_profile, :comprehensive),
        priority: Keyword.get(opts, :priority, :normal)
      }
    )

    :ok
  end

  defp emit_investigation_finished(investigation, profile, duration_ms, status) do
    RuntimeAdapter.step_finished(
      investigation.id,
      investigation.id,
      to_string(status),
      %{
        person_name: profile.full_name,
        person_id: profile.id
      },
      duration_ms,
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}"
    )

    :ok
  end

  defp emit_investigation_failed(person_name, reason, duration_ms, opts) do
    # Generate a temporary ID for failed investigation
    temp_id = "failed-#{System.unique_integer([:positive])}"

    RuntimeAdapter.step_failed(
      temp_id,
      temp_id,
      inspect(reason),
      %{
        person_name: person_name,
        operation_profile: Keyword.get(opts, :operation_profile, :comprehensive),
        duration_ms: duration_ms
      },
      :person_investigation_orchestrator,
      "person-investigation-#{person_name}"
    )

    :ok
  end

  defp emit_collectors_started(investigation, profile, collectors) do
    RuntimeAdapter.step_started(
      investigation.id,
      "#{investigation.id}-collectors",
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}",
      %{
        person_name: profile.full_name,
        collector_count: Enum.count(collectors),
        collectors: Enum.map(collectors, &inspect/1)
      }
    )

    :ok
  end

  defp emit_collectors_finished(investigation, profile, successful, failed) do
    RuntimeAdapter.step_finished(
      investigation.id,
      "#{investigation.id}-collectors",
      "ok",
      %{
        person_name: profile.full_name,
        successful_count: successful,
        failed_count: failed,
        total_collectors: successful + failed
      },
      nil,
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}"
    )

    :ok
  end

  defp emit_collector_started(investigation, profile, collector_module) do
    collector_name = collector_module |> Module.split() |> List.last()

    RuntimeAdapter.step_started(
      investigation.id,
      "#{investigation.id}-collector-#{collector_name}",
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}",
      %{
        person_name: profile.full_name,
        collector: collector_name,
        collector_module: inspect(collector_module)
      }
    )

    :ok
  end

  defp emit_collector_finished(investigation, profile, collector_module, result) do
    collector_name = collector_module |> Module.split() |> List.last()

    RuntimeAdapter.step_finished(
      investigation.id,
      "#{investigation.id}-collector-#{collector_name}",
      "ok",
      %{
        person_name: profile.full_name,
        collector: collector_name,
        result_summary: summarize_collector_result(result)
      },
      nil,
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}"
    )

    :ok
  end

  defp emit_collector_failed(investigation, profile, collector_module, error) do
    collector_name = collector_module |> Module.split() |> List.last()

    RuntimeAdapter.step_failed(
      investigation.id,
      "#{investigation.id}-collector-#{collector_name}",
      Exception.message(error),
      %{
        person_name: profile.full_name,
        collector: collector_name,
        error_type: error.__struct__ |> to_string()
      },
      :person_investigation_orchestrator,
      "person-investigation-#{profile.id}"
    )

    :ok
  end

  defp summarize_collector_result(result) when is_map(result) do
    Map.take(result, [:record_count, :status, :data_collected])
  end

  defp summarize_collector_result(result) when is_list(result) do
    %{record_count: Enum.count(result), type: :list}
  end

  defp summarize_collector_result(_result) do
    %{status: :collected}
  end
end
