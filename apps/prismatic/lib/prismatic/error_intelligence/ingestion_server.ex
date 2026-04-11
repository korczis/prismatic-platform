# TACH:BENCHMARK_OK - Sub-millisecond ETS operations, PubSub broadcast
# KNOW:INTERNAL - Internal infrastructure GenServer
defmodule Prismatic.ErrorIntelligence.IngestionServer do
  @moduledoc """
  GenServer that processes incoming frontend/runtime error events.

  Provides a non-blocking ingestion pipeline that:
  1. Normalizes incoming raw payloads
  2. Classifies severity, impact, and probable cause
  3. Deduplicates via fingerprint-based incident grouping
  4. Persists events and incidents to the database
  5. Broadcasts real-time updates via PubSub
  6. Emits telemetry events for observability

  ## Backpressure

  Events are processed asynchronously via `cast/2` to avoid blocking
  the caller. A bounded internal buffer prevents memory exhaustion
  under sustained error storms.

  ## PubSub Topics

  - `"error_intelligence"` - All incident updates (new, updated, resolved)
  - `"error_intelligence:critical"` - Critical severity incidents only

  ## Telemetry Events

  - `[:prismatic, :error_intelligence, :ingested]` - Event ingested
  - `[:prismatic, :error_intelligence, :classified]` - Event classified
  - `[:prismatic, :error_intelligence, :incident_created]` - New incident
  - `[:prismatic, :error_intelligence, :incident_updated]` - Incident count bumped
  """

  use GenServer

  require Logger

  @type t :: map()

  alias Prismatic.ErrorIntelligence.Classifier
  alias Prismatic.ErrorIntelligence.Normalizer
  alias Prismatic.Repo

  @pubsub_topic "error_intelligence"
  @critical_topic "error_intelligence:critical"
  @max_buffer_size 500
  @batch_interval_ms 2_000

  # Client API

  @doc """
  Starts the ingestion server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ingest a raw error event payload from the browser.

  Non-blocking cast - returns immediately. The event will be processed
  asynchronously.

  ## Parameters

  - `raw_payload` - Raw map from the browser error capture hook.

  ## Examples

      iex> Prismatic.ErrorIntelligence.IngestionServer.ingest(%{"message" => "test", "source" => "frontend_js"})
      :ok

  """
  @spec ingest(map()) :: :ok
  def ingest(raw_payload) when is_map(raw_payload) do
    GenServer.cast(__MODULE__, {:ingest, raw_payload})
  end

  @doc """
  Get current ingestion server stats.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    Process.send_after(self(), :flush_batch, @batch_interval_ms)

    state = %{
      buffer: [],
      buffer_size: 0,
      total_ingested: 0,
      total_dropped: 0,
      total_incidents_created: 0,
      total_incidents_updated: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[ErrorIntelligence.IngestionServer] Started")
    {:ok, state}
  end

  @impl true
  def handle_cast({:ingest, raw_payload}, state) do
    if state.buffer_size >= @max_buffer_size do
      :telemetry.execute(
        [:prismatic, :error_intelligence, :dropped],
        %{count: 1},
        %{reason: :buffer_full}
      )

      {:noreply, %{state | total_dropped: state.total_dropped + 1}}
    else
      {:noreply,
       %{state | buffer: [raw_payload | state.buffer], buffer_size: state.buffer_size + 1}}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      buffer_size: state.buffer_size,
      total_ingested: state.total_ingested,
      total_dropped: state.total_dropped,
      total_incidents_created: state.total_incidents_created,
      total_incidents_updated: state.total_incidents_updated,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:flush_batch, %{buffer: [], buffer_size: 0} = state) do
    Process.send_after(self(), :flush_batch, @batch_interval_ms)
    {:noreply, state}
  end

  def handle_info(:flush_batch, state) do
    batch = Enum.reverse(state.buffer)
    batch_size = state.buffer_size

    {created, updated} = process_batch(batch)

    :telemetry.execute(
      [:prismatic, :error_intelligence, :batch_processed],
      %{count: batch_size, incidents_created: created, incidents_updated: updated},
      %{}
    )

    Process.send_after(self(), :flush_batch, @batch_interval_ms)

    {:noreply,
     %{
       state
       | buffer: [],
         buffer_size: 0,
         total_ingested: state.total_ingested + batch_size,
         total_incidents_created: state.total_incidents_created + created,
         total_incidents_updated: state.total_incidents_updated + updated
     }}
  end

  # Batch processing

  @spec process_batch([map()]) :: {non_neg_integer(), non_neg_integer()}
  defp process_batch(batch) do
    Enum.reduce(batch, {0, 0}, fn raw, {created_acc, updated_acc} ->
      case process_single(raw) do
        {:created, _incident} -> {created_acc + 1, updated_acc}
        {:updated, _incident} -> {created_acc, updated_acc + 1}
        :error -> {created_acc, updated_acc}
      end
    end)
  end

  @spec process_single(map()) :: {:created, map()} | {:updated, map()} | :error
  defp process_single(raw) do
    with {:ok, normalized} <- Normalizer.normalize(raw) do
      classification = Classifier.classify(normalized)

      :telemetry.execute(
        [:prismatic, :error_intelligence, :classified],
        %{count: 1},
        %{
          severity: classification.severity,
          source: normalized.source,
          cause: classification.probable_cause
        }
      )

      upsert_incident(normalized, classification)
    else
      {:error, reason} ->
        Logger.warning("[ErrorIntelligence] Failed to normalize event: #{inspect(reason)}")
        :error
    end
  end

  @spec upsert_incident(map(), map()) :: {:created, map()} | {:updated, map()} | :error
  defp upsert_incident(normalized, classification) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    fingerprint = normalized.fingerprint

    case Repo.get_by(Prismatic.ErrorIntelligence.Incident, fingerprint: fingerprint) do
      nil ->
        create_incident(normalized, classification, now)

      existing ->
        update_incident(existing, normalized, classification, now)
    end
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.error("[ErrorIntelligence] Database error: #{Exception.message(e)}")
      :error
  end

  @spec create_incident(map(), map(), DateTime.t()) :: {:created, map()} | :error
  defp create_incident(normalized, classification, now) do
    incident_attrs = %{
      fingerprint: normalized.fingerprint,
      first_seen_at: now,
      last_seen_at: now,
      count: 1,
      severity: classification.severity,
      source: normalized.source,
      route: normalized.route,
      status: :open,
      probable_cause: to_string(classification.probable_cause),
      suggested_fix: classification.suggested_fix,
      auto_fix_available: classification.auto_fix_available,
      seo_impact: classification.seo_impact,
      ux_impact: classification.ux_impact,
      sample_message: String.slice(normalized.message || "", 0, 4096),
      sample_stack: String.slice(normalized.stack || "", 0, 16_384),
      evidence: build_evidence(normalized)
    }

    case %Prismatic.ErrorIntelligence.Incident{}
         |> Prismatic.ErrorIntelligence.Incident.changeset(incident_attrs)
         |> Repo.insert() do
      {:ok, incident} ->
        insert_event(incident, normalized, classification, now)
        broadcast_incident(:new, incident)

        :telemetry.execute(
          [:prismatic, :error_intelligence, :incident_created],
          %{count: 1},
          %{severity: classification.severity, source: normalized.source}
        )

        {:created, incident}

      {:error, changeset} ->
        Logger.warning(
          "[ErrorIntelligence] Failed to create incident: #{inspect(changeset.errors)}"
        )

        :error
    end
  end

  @spec update_incident(map(), map(), map(), DateTime.t()) :: {:updated, map()} | :error
  defp update_incident(existing, normalized, classification, now) do
    # Escalate severity if new event is more severe
    new_severity = escalate_severity(existing.severity, classification.severity)

    update_attrs = %{
      last_seen_at: now,
      count: existing.count + 1,
      severity: new_severity,
      sample_message: String.slice(normalized.message || "", 0, 4096)
    }

    # Reopen if was resolved and error recurs
    update_attrs =
      if existing.status == :resolved do
        Map.put(update_attrs, :status, :open)
      else
        update_attrs
      end

    case existing
         |> Prismatic.ErrorIntelligence.Incident.changeset(update_attrs)
         |> Repo.update() do
      {:ok, incident} ->
        insert_event(incident, normalized, classification, now)
        broadcast_incident(:updated, incident)

        :telemetry.execute(
          [:prismatic, :error_intelligence, :incident_updated],
          %{count: 1},
          %{severity: new_severity, fingerprint: incident.fingerprint}
        )

        {:updated, incident}

      {:error, changeset} ->
        Logger.warning(
          "[ErrorIntelligence] Failed to update incident: #{inspect(changeset.errors)}"
        )

        :error
    end
  end

  @spec insert_event(map(), map(), map(), DateTime.t()) :: :ok
  defp insert_event(incident, normalized, classification, now) do
    event_attrs = %{
      fingerprint: normalized.fingerprint,
      incident_id: incident.id,
      source: normalized.source,
      message: String.slice(normalized.message || "", 0, 4096),
      stack: if(normalized.stack, do: String.slice(normalized.stack, 0, 16_384)),
      file: normalized.file,
      line: normalized.line,
      column: normalized.column,
      route: normalized.route,
      url: normalized.url,
      severity: classification.severity,
      probable_cause: to_string(classification.probable_cause),
      context: build_context(normalized),
      occurred_at: now
    }

    case %Prismatic.ErrorIntelligence.Event{}
         |> Prismatic.ErrorIntelligence.Event.changeset(event_attrs)
         |> Repo.insert() do
      {:ok, _event} ->
        :telemetry.execute(
          [:prismatic, :error_intelligence, :ingested],
          %{count: 1},
          %{source: normalized.source}
        )

        :ok

      {:error, changeset} ->
        Logger.warning("[ErrorIntelligence] Failed to insert event: #{inspect(changeset.errors)}")
        :ok
    end
  end

  @spec broadcast_incident(atom(), map()) :: :ok
  defp broadcast_incident(type, incident) do
    payload = %{type: type, incident: incident}
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, {"incident_update", payload})

    if incident.severity in [:critical, :high] do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, @critical_topic, {"critical_incident", payload})
    end

    :ok
  rescue
    # PubSub may not be available in test/standalone contexts
    e in [ArgumentError, UndefinedFunctionError] ->
      Logger.debug("[ErrorIntelligence] PubSub unavailable: #{Exception.message(e)}")
      :ok
  end

  @severity_order %{critical: 0, high: 1, medium: 2, low: 3, noisy: 4}

  @spec escalate_severity(atom(), atom()) :: atom()
  defp escalate_severity(current, new) do
    if Map.get(@severity_order, new, 4) < Map.get(@severity_order, current, 4) do
      new
    else
      current
    end
  end

  @spec build_evidence(map()) :: map()
  defp build_evidence(normalized) do
    %{
      user_agent: normalized.user_agent,
      viewport: normalized.viewport,
      locale: normalized.locale,
      liveview_module: normalized.liveview_module,
      liveview_event: normalized.liveview_event,
      component_id: normalized.component_id,
      target_id: normalized.target_id,
      sw_request_url: normalized.sw_request_url,
      sw_method: normalized.sw_method,
      sw_strategy: normalized.sw_strategy,
      network_status: normalized.network_status,
      resource_type: normalized.resource_type
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  @spec build_context(map()) :: map()
  defp build_context(normalized) do
    build_evidence(normalized)
    |> Map.merge(%{
      referrer: normalized.referrer,
      session_id: normalized.session_id,
      request_id: normalized.request_id,
      release_version: normalized.release_version,
      git_sha: normalized.git_sha
    })
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end
end
