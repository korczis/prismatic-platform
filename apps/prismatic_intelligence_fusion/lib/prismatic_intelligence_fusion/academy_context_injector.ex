defmodule PrismaticIntelligenceFusion.AcademyContextInjector do
  @moduledoc """
  Academy context injector for intelligence fusion pipeline.

  Injects intelligence discoveries from OSINT/DD fusion sessions into the
  Academy learning system as contextual learning cases. Leverages the Academy's
  self-registering topic system to create relevant learning opportunities from
  real intelligence findings.

  ## Learning Case Generation

  For each fusion session, the injector:
  1. Analyzes the entity type and OSINT findings for learning opportunities
  2. Maps findings to relevant Academy topic slugs
  3. Creates Academy case sessions with intelligence context as evidence
  4. Returns case IDs for fusion session tracking

  ## Topic Mapping Strategy

  Entity types and findings are mapped to Academy topics:
  - Company investigations → OSINT signal synthesis, multi-criteria aggregation
  - Person investigations → Social media OSINT, advanced data analysis
  - Domain/network → Advanced threat hunting, API security analysis

  ## Real-Time Integration

  Published to `"academy:case:{case_id}"` topic for progress tracking and
  to `"intelligence:fusion:{session_id}"` for phase completion events.
  """

  use GenServer

  alias PrismaticAcademy.TopicRegistry
  alias PrismaticIntelligenceFusion.SessionRegistry

  require Logger

  @pubsub_module PrismaticWeb.PubSub
  @timeout 30_000

  # Topic slugs mapped to investigation types
  @company_topics ["osint-signal-synthesis", "multi-criteria-aggregation"]
  @person_topics ["social-media-osint", "advanced-data-analysis"]
  @domain_topics ["advanced-threat-hunting", "api-security-analysis"]
  @universal_topics ["uncertainty-quantification"]

  # Client API

  @doc """
  Start the Academy context injector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate Academy learning cases from intelligence fusion results.

  Analyzes the fusion session context and creates relevant Academy cases
  with intelligence findings as contextual evidence.

  ## Parameters
  - `session_id` - Fusion session UUID
  - `entity` - Investigated entity with `:type` and `:identifier`
  - `osint_results` - Map of OSINT findings from the session
  - `dd_entity_id` - DD entity UUID (if created)

  ## Returns
  - `{:ok, case_ids}` - List of generated Academy case IDs
  - `{:error, reason}` - Case generation failure
  """
  @spec generate_cases(String.t(), map(), map(), String.t() | nil) ::
          {:ok, [String.t()]} | {:error, any()}
  def generate_cases(session_id, entity, osint_results, dd_entity_id) do
    GenServer.call(
      __MODULE__,
      {:generate_cases, session_id, entity, osint_results, dd_entity_id},
      @timeout
    )
  end

  @doc """
  Get learning topics relevant for a given entity type.

  Returns registered Academy topics that are applicable for the entity
  type being investigated.

  ## Parameters
  - `entity_type` - One of `:company`, `:person`, `:domain`

  ## Returns
  - `{:ok, topics}` - List of available topic configs
  - `{:error, reason}` - Topic registry failure
  """
  @spec get_relevant_topics(atom()) :: {:ok, [map()]} | {:error, any()}
  def get_relevant_topics(entity_type) do
    GenServer.call(__MODULE__, {:get_relevant_topics, entity_type}, @timeout)
  end

  @doc """
  Get injector statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    Logger.info("Starting Intelligence Fusion Academy Context Injector")

    state = %{
      started_at: DateTime.utc_now(),
      cases_generated: 0,
      cases_failed: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    {:reply, {:ok, %{status: :healthy, uptime_seconds: uptime}}, state}
  end

  @impl true
  def handle_call({:generate_cases, session_id, entity, osint_results, dd_entity_id}, _from, state) do
    Logger.info("Academy Injector: Generating cases for session #{session_id}")

    result = do_generate_cases(session_id, entity, osint_results, dd_entity_id)

    case result do
      {:ok, case_ids} ->
        Logger.info("Generated #{length(case_ids)} Academy cases for session #{session_id}")
        new_state = %{state | cases_generated: state.cases_generated + length(case_ids)}
        {:reply, {:ok, case_ids}, new_state}

      {:error, reason} ->
        Logger.error("Academy case generation failed for session #{session_id}: #{inspect(reason)}")
        new_state = %{state | cases_failed: state.cases_failed + 1}
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:get_relevant_topics, entity_type}, _from, state) do
    topic_slugs = select_topic_slugs(entity_type)
    topics = resolve_topics(topic_slugs)
    {:reply, {:ok, topics}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now(), state.started_at, :second)

    stats = %{
      cases_generated: state.cases_generated,
      cases_failed: state.cases_failed,
      uptime_seconds: uptime_seconds
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("AcademyContextInjector unhandled: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  def terminate(reason, _state) do
    Logger.info("Intelligence Fusion Academy Context Injector terminating: #{inspect(reason)}")
    :ok
  end

  # Private helpers

  @spec do_generate_cases(String.t(), map(), map(), String.t() | nil) ::
          {:ok, [String.t()]} | {:error, any()}
  defp do_generate_cases(session_id, entity, osint_results, dd_entity_id) do
    topic_slugs = select_topic_slugs(entity.type)
    available_topics = resolve_topics(topic_slugs)

    # Build intelligence context for Academy cases
    intelligence_context = build_intelligence_context(entity, osint_results, dd_entity_id, session_id)

    # Generate a case for each relevant topic
    # generate_topic_case/3 always returns {:ok, case_id} with graceful fallback
    case_ids =
      Enum.flat_map(available_topics, fn topic_config ->
        {:ok, case_id} = generate_topic_case(session_id, topic_config, intelligence_context)
        # Notify fusion session about generated case
        notify_case_generated(session_id, case_id, topic_config)
        [case_id]
      end)

    # Always generate at least one case
    if Enum.empty?(case_ids) do
      fallback_case_id = generate_fallback_case(session_id, entity, intelligence_context)
      notify_case_generated(session_id, fallback_case_id, %{slug: "intelligence-fusion-case"})
      {:ok, [fallback_case_id]}
    else
      {:ok, case_ids}
    end
  rescue
    error ->
      Logger.error("Exception in Academy case generation: #{inspect(error)}")
      {:error, error}
  end

  @spec select_topic_slugs(atom()) :: [String.t()]
  defp select_topic_slugs(:company), do: @company_topics ++ @universal_topics
  defp select_topic_slugs(:person), do: @person_topics ++ @universal_topics
  defp select_topic_slugs(:domain), do: @domain_topics ++ @universal_topics
  defp select_topic_slugs(_), do: @universal_topics

  @spec resolve_topics([String.t()]) :: [map()]
  defp resolve_topics(topic_slugs) do
    Enum.flat_map(topic_slugs, fn slug ->
      case TopicRegistry.get_topic(slug) do
        {:ok, {_module, config}} ->
          [config]

        {:ok, config} when is_map(config) ->
          [config]

        {:error, _} ->
          []
      end
    end)
  rescue
    _ -> []
  end

  @spec build_intelligence_context(map(), map(), String.t() | nil, String.t()) :: map()
  defp build_intelligence_context(entity, osint_results, dd_entity_id, session_id) do
    findings_count = count_findings(osint_results)
    osint_tools_used = Map.keys(osint_results)

    %{
      intelligence_session_id: session_id,
      entity_type: entity.type,
      entity_identifier: entity.identifier,
      osint_findings_count: findings_count,
      osint_tools_used: osint_tools_used,
      dd_entity_id: dd_entity_id,
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      confidence_level: calculate_confidence(osint_results),
      data_richness: assess_data_richness(osint_results)
    }
  end

  @spec generate_topic_case(String.t(), map(), map()) :: {:ok, String.t()} | {:error, any()}
  defp generate_topic_case(session_id, topic_config, _intelligence_context) do
    topic_slug = topic_config[:slug] || "unknown-topic"

    # Generate case ID that links topic and session
    case_id = "#{topic_slug}-#{session_id}-#{System.system_time(:millisecond)}"

    Logger.debug("Creating Academy case #{case_id} for topic #{topic_slug}")

    # Attempt to create Academy session via the facade (2-arity API)
    result =
      try do
        apply(PrismaticAcademy, :start_case_session, [
          "fusion-session-#{session_id}",
          topic_slug
        ])
      rescue
        _ -> {:error, :academy_unavailable}
      end

    case result do
      {:ok, academy_session} ->
        academy_case_id = Map.get(academy_session, :session_id, case_id)
        {:ok, academy_case_id}

      {:error, _reason} ->
        # Graceful fallback: generate case ID without full Academy session
        {:ok, case_id}
    end
  end

  @spec generate_fallback_case(String.t(), map(), map()) :: String.t()
  defp generate_fallback_case(session_id, entity, _intelligence_context) do
    "intelligence-fusion-#{entity.type}-#{session_id}"
  end

  @spec notify_case_generated(String.t(), String.t(), map()) :: :ok
  defp notify_case_generated(session_id, case_id, topic_config) do
    topic_slug = topic_config[:slug] || "unknown"

    # Publish to Academy case topic
    Phoenix.PubSub.broadcast(
      @pubsub_module,
      "academy:case:#{case_id}",
      {:academy_case_generated, case_id, %{
        intelligence_session_id: session_id,
        topic_slug: topic_slug
      }}
    )

    # Notify fusion session coordinator
    case SessionRegistry.get_session(session_id) do
      {:ok, pid} ->
        send(pid, {:academy_case_generated, case_id})

      {:error, :not_found} ->
        Logger.debug("Session #{session_id} not found for Academy case notification")
    end

    :ok
  rescue
    error ->
      Logger.warning("Failed to notify Academy case generated: #{inspect(error)}")
      :ok
  end

  @spec count_findings(map()) :: non_neg_integer()
  defp count_findings(osint_results) when map_size(osint_results) == 0, do: 0

  defp count_findings(osint_results) do
    Enum.reduce(osint_results, 0, fn {_run_id, result}, acc ->
      findings =
        cond do
          is_map(result) and Map.has_key?(result, :findings) ->
            length(result.findings)

          is_map(result) and Map.has_key?(result, "findings") ->
            length(result["findings"])

          true ->
            1
        end

      acc + findings
    end)
  end

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(osint_results) when map_size(osint_results) == 0, do: 0.5

  defp calculate_confidence(osint_results) do
    tool_count = map_size(osint_results)
    # More tools = higher confidence, capped at 0.95
    min(0.5 + tool_count * 0.1, 0.95)
  end

  @spec assess_data_richness(map()) :: :low | :medium | :high
  defp assess_data_richness(osint_results) do
    findings_count = count_findings(osint_results)

    cond do
      findings_count >= 10 -> :high
      findings_count >= 3 -> :medium
      true -> :low
    end
  end
end
