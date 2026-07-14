# KNOW:INTERNAL - Internal infrastructure context module
defmodule Prismatic.ErrorIntelligence do
  @moduledoc """
  Context module for the Error Intelligence system.

  Provides querying, filtering, and management functions for error incidents,
  events, and remediations. This is the primary API for the Error Intelligence
  dashboard and any programmatic access.

  ## Architecture

  The Error Intelligence pipeline:

  1. **Capture** - Browser JS hook captures errors via `window.onerror`,
     `unhandledrejection`, LiveView hook failures, service worker errors,
     and network failures.

  2. **Transport** - Errors are batched and sent to the server via LiveView
     `pushEvent` or REST endpoint with debouncing and backpressure.

  3. **Ingest** - `IngestionServer` normalizes, classifies, fingerprints,
     and persists events into incidents.

  4. **Broadcast** - PubSub broadcasts incident updates in real-time to
     connected dashboards.

  5. **Query** - This module provides paginated, filtered access to
     incidents and events for the dashboard UI.

  ## PubSub Topics

  Subscribe to `"error_intelligence"` for all incident updates.
  Subscribe to `"error_intelligence:critical"` for critical-only alerts.

  ## Examples

      # List recent incidents
      {:ok, incidents} = Prismatic.ErrorIntelligence.list_incidents(%{status: :open, limit: 50})

      # Get incident detail with events
      {:ok, incident} = Prismatic.ErrorIntelligence.get_incident_with_events(incident_id)

      # Acknowledge an incident
      {:ok, incident} = Prismatic.ErrorIntelligence.update_incident_status(incident_id, :acknowledged)

  """

  import Ecto.Query

  require Logger

  alias Prismatic.ErrorIntelligence.Event
  alias Prismatic.ErrorIntelligence.Incident
  alias Prismatic.ErrorIntelligence.Remediation
  alias Prismatic.Repo

  @max_limit 200
  @default_limit 50

  # ── Incidents ──────────────────────────────────────────────────────

  @doc """
  List incidents with optional filters and pagination.

  ## Filters

  - `:status` - Filter by status atom (`:open`, `:acknowledged`, `:resolved`, `:ignored`)
  - `:severity` - Filter by severity atom
  - `:source` - Filter by error source atom
  - `:finding_kind` - Filter by canonical Finding kind atom (`:runtime_error`, `:test_failure`, …)
  - `:route` - Filter by route string (prefix match)
  - `:since` - Only incidents with `last_seen_at` after this DateTime
  - `:search` - Full-text search on sample_message
  - `:limit` - Max results (default 50, max 200)
  - `:offset` - Pagination offset (default 0)

  ## Examples

      iex> {:ok, incidents} = Prismatic.ErrorIntelligence.list_incidents(%{status: :open, limit: 10})
      iex> is_list(incidents)
      true

  """
  @spec list_incidents(map()) :: {:ok, [Incident.t()]}
  def list_incidents(filters \\ %{}) do
    limit = min(Map.get(filters, :limit, @default_limit), @max_limit)
    offset = Map.get(filters, :offset, 0)

    query =
      Incident
      |> order_by([i], desc: i.last_seen_at)
      |> limit(^limit)
      |> offset(^offset)
      |> apply_incident_filters(filters)

    {:ok, Repo.all(query)}
  end

  @doc """
  Get a single incident by ID with preloaded events (limited to most recent 50).

  ## Examples

      iex> {:error, :not_found} = Prismatic.ErrorIntelligence.get_incident_with_events("non-existent-id")

  """
  @spec get_incident_with_events(String.t()) :: {:ok, Incident.t()} | {:error, :not_found}
  def get_incident_with_events(incident_id) do
    recent_events_query = from(e in Event, order_by: [desc: e.occurred_at], limit: 50)

    case Repo.get(Incident, incident_id) do
      nil -> {:error, :not_found}
      incident -> {:ok, Repo.preload(incident, events: recent_events_query, remediations: [])}
    end
  end

  @doc """
  Get a single incident by ID.
  """
  @spec get_incident(String.t()) :: {:ok, Incident.t()} | {:error, :not_found}
  def get_incident(incident_id) do
    case Repo.get(Incident, incident_id) do
      nil -> {:error, :not_found}
      incident -> {:ok, incident}
    end
  end

  @doc """
  Update an incident's status.

  ## Examples

      Prismatic.ErrorIntelligence.update_incident_status(id, :acknowledged)
      Prismatic.ErrorIntelligence.update_incident_status(id, :resolved)
      Prismatic.ErrorIntelligence.update_incident_status(id, :ignored)

  """
  @spec update_incident_status(String.t(), atom()) :: {:ok, Incident.t()} | {:error, term()}
  def update_incident_status(incident_id, new_status) do
    case Repo.get(Incident, incident_id) do
      nil ->
        {:error, :not_found}

      incident ->
        incident
        |> Incident.status_changeset(%{status: new_status})
        |> Repo.update()
        |> case do
          {:ok, updated} ->
            broadcast_status_change(updated)
            {:ok, updated}

          error ->
            error
        end
    end
  end

  @doc """
  Count incidents grouped by severity for dashboard stats.
  """
  @spec incident_counts_by_severity() :: map()
  def incident_counts_by_severity do
    Incident
    |> where([i], i.status in [:open, :acknowledged])
    |> group_by([i], i.severity)
    |> select([i], {i.severity, count(i.id)})
    |> limit(20)
    |> Repo.all()
    |> Map.new()
  end

  @doc """
  Count incidents grouped by source for dashboard stats.
  """
  @spec incident_counts_by_source() :: map()
  def incident_counts_by_source do
    Incident
    |> where([i], i.status in [:open, :acknowledged])
    |> group_by([i], i.source)
    |> select([i], {i.source, count(i.id)})
    |> limit(20)
    |> Repo.all()
    |> Map.new()
  end

  @doc """
  Count open/acknowledged incidents grouped by canonical Finding kind.

  Powers the generalized epistemic-maintenance dashboard (runtime errors vs.
  test failures vs. doctrine violations vs. …).
  """
  @spec incident_counts_by_finding_kind() :: map()
  def incident_counts_by_finding_kind do
    Incident
    |> where([i], i.status in [:open, :acknowledged])
    |> group_by([i], i.finding_kind)
    |> select([i], {i.finding_kind, count(i.id)})
    |> limit(20)
    |> Repo.all()
    |> Map.new()
  end

  @doc """
  Get top incidents by occurrence count (most frequent errors).
  """
  @spec top_incidents(non_neg_integer()) :: [Incident.t()]
  def top_incidents(limit \\ 10) do
    bounded_limit = min(limit, @max_limit)

    Incident
    |> where([i], i.status in [:open, :acknowledged])
    |> order_by([i], desc: i.count)
    |> limit(^bounded_limit)
    |> Repo.all()
  end

  @doc """
  Get total counts for dashboard summary.
  """
  @spec summary_stats() :: map()
  def summary_stats do
    total_open =
      Incident
      |> where([i], i.status == :open)
      |> select([i], count(i.id))
      |> Repo.one() || 0

    total_acknowledged =
      Incident
      |> where([i], i.status == :acknowledged)
      |> select([i], count(i.id))
      |> Repo.one() || 0

    total_resolved_24h =
      Incident
      |> where([i], i.status == :resolved and i.updated_at > ago(24, "hour"))
      |> select([i], count(i.id))
      |> Repo.one() || 0

    events_24h =
      Event
      |> where([e], e.occurred_at > ago(24, "hour"))
      |> select([e], count(e.id))
      |> Repo.one() || 0

    %{
      total_open: total_open,
      total_acknowledged: total_acknowledged,
      total_resolved_24h: total_resolved_24h,
      events_24h: events_24h
    }
  end

  # ── Remediations ──────────────────────────────────────────────────

  @doc """
  Create a remediation record for an incident.
  """
  @spec create_remediation(map()) :: {:ok, Remediation.t()} | {:error, Ecto.Changeset.t()}
  def create_remediation(attrs) do
    %Remediation{}
    |> Remediation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  List remediations for an incident.
  """
  @spec list_remediations(String.t()) :: [Remediation.t()]
  def list_remediations(incident_id) do
    Remediation
    |> where([r], r.incident_id == ^incident_id)
    |> order_by([r], desc: r.inserted_at)
    |> limit(50)
    |> Repo.all()
  end

  # ── Pruning ──────────────────────────────────────────────────────

  @doc """
  Prune old events beyond the retention period.

  Keeps incidents but removes individual events older than the specified
  number of days to manage database size.
  """
  @spec prune_events(non_neg_integer()) :: {non_neg_integer(), nil}
  def prune_events(days \\ 30) do
    cutoff =
      DateTime.utc_now() |> DateTime.add(-days * 86_400, :second) |> DateTime.truncate(:second)

    Event
    |> where([e], e.occurred_at < ^cutoff)
    |> Repo.delete_all()
  end

  @doc """
  Prune resolved/ignored incidents older than the retention period.
  """
  @spec prune_incidents(non_neg_integer()) :: {non_neg_integer(), nil}
  def prune_incidents(days \\ 90) do
    cutoff =
      DateTime.utc_now() |> DateTime.add(-days * 86_400, :second) |> DateTime.truncate(:second)

    Incident
    |> where([i], i.status in [:resolved, :ignored] and i.last_seen_at < ^cutoff)
    |> Repo.delete_all()
  end

  # ── Private ──────────────────────────────────────────────────────

  @spec apply_incident_filters(Ecto.Query.t(), map()) :: Ecto.Query.t()
  defp apply_incident_filters(query, filters) do
    query
    |> maybe_filter_status(filters)
    |> maybe_filter_severity(filters)
    |> maybe_filter_source(filters)
    |> maybe_filter_finding_kind(filters)
    |> maybe_filter_route(filters)
    |> maybe_filter_since(filters)
    |> maybe_filter_search(filters)
  end

  defp maybe_filter_status(query, %{status: status}) when is_atom(status),
    do: where(query, [i], i.status == ^status)

  defp maybe_filter_status(query, _), do: query

  defp maybe_filter_severity(query, %{severity: severity}) when is_atom(severity),
    do: where(query, [i], i.severity == ^severity)

  defp maybe_filter_severity(query, _), do: query

  defp maybe_filter_source(query, %{source: source}) when is_atom(source),
    do: where(query, [i], i.source == ^source)

  defp maybe_filter_source(query, _), do: query

  defp maybe_filter_finding_kind(query, %{finding_kind: kind}) when is_atom(kind),
    do: where(query, [i], i.finding_kind == ^kind)

  defp maybe_filter_finding_kind(query, _), do: query

  defp maybe_filter_route(query, %{route: route}) when is_binary(route) and route != "",
    do: where(query, [i], ilike(i.route, ^"#{route}%"))

  defp maybe_filter_route(query, _), do: query

  defp maybe_filter_since(query, %{since: %DateTime{} = since}),
    do: where(query, [i], i.last_seen_at >= ^since)

  defp maybe_filter_since(query, _), do: query

  defp maybe_filter_search(query, %{search: search}) when is_binary(search) and search != "" do
    search_term = "%#{search}%"
    where(query, [i], ilike(i.sample_message, ^search_term))
  end

  defp maybe_filter_search(query, _), do: query

  @spec broadcast_status_change(Incident.t()) :: :ok
  defp broadcast_status_change(incident) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "error_intelligence",
      {"incident_update",
       %{
         type: :status_changed,
         incident: incident
       }}
    )

    :ok
  rescue
    e in [ArgumentError, UndefinedFunctionError] ->
      Logger.debug("[ErrorIntelligence] PubSub unavailable: #{Exception.message(e)}")
      :ok
  end
end
