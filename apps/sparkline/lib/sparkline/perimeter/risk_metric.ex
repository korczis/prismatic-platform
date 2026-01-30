defmodule Sparkline.Perimeter.RiskMetric do
  @moduledoc """
  Ecto schema for risk metric time series data.

  Stores temporal risk metrics for trend analysis, pattern detection,
  and predictive risk modeling.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  @type t :: %__MODULE__{
          id: binary(),
          workspace_id: binary(),
          workspace: Workspace.t() | Ecto.Association.NotLoaded.t(),
          domain: String.t(),
          metric_type: String.t(),
          timestamp: DateTime.t(),
          value: float(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "risk_metrics" do
    field(:domain, :string)
    field(:metric_type, :string)
    field(:timestamp, :utc_datetime_usec)
    field(:value, :float)
    field(:metadata, :map, default: %{})

    belongs_to(:workspace, Workspace)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(workspace_id domain metric_type timestamp value)a
  @optional_fields ~w(metadata)a
  @valid_metric_types ~w(
    overall_score
    network_security
    application_security
    patching_cadence
    dns_email_security
    threat_intelligence
    compliance
    cloud_security
    vulnerability_count
    open_ports
    exposed_services
    patch_age
    ioc_matches
    compliance_gaps
  )

  @doc """
  Changeset for creating or updating a risk metric.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(metric, attrs) do
    metric
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:metric_type, @valid_metric_types)
    |> validate_number(:value, greater_than_or_equal_to: 0.0)
    |> foreign_key_constraint(:workspace_id)
    |> unique_constraint([:workspace_id, :domain, :metric_type, :timestamp],
      name: :risk_metrics_unique_index
    )
  end

  # ============================================================================
  # Query Functions
  # ============================================================================

  @doc """
  Records a new metric value.
  """
  @spec record(binary(), String.t(), String.t(), float(), map()) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  def record(workspace_id, domain, metric_type, value, metadata \\ %{}) do
    %__MODULE__{}
    |> changeset(%{
      workspace_id: workspace_id,
      domain: domain,
      metric_type: metric_type,
      timestamp: DateTime.utc_now(),
      value: value,
      metadata: metadata
    })
    |> Repo.insert(
      on_conflict: {:replace, [:value, :metadata, :updated_at]},
      conflict_target: [:workspace_id, :domain, :metric_type, :timestamp]
    )
  end

  @doc """
  Records multiple metrics in a batch.
  """
  @spec record_batch(binary(), String.t(), list(map())) :: {:ok, integer()}
  def record_batch(workspace_id, domain, metrics) do
    timestamp = DateTime.utc_now()

    entries =
      Enum.map(metrics, fn metric ->
        %{
          workspace_id: workspace_id,
          domain: domain,
          metric_type: metric.metric_type,
          timestamp: timestamp,
          value: metric.value,
          metadata: Map.get(metric, :metadata, %{}),
          inserted_at: timestamp,
          updated_at: timestamp
        }
      end)

    {count, _} =
      Repo.insert_all(__MODULE__, entries,
        on_conflict: {:replace, [:value, :metadata, :updated_at]},
        conflict_target: [:workspace_id, :domain, :metric_type, :timestamp]
      )

    {:ok, count}
  end

  @doc """
  Gets metric history for a domain.
  """
  @spec get_history(binary(), String.t(), String.t(), keyword()) :: list(t())
  def get_history(workspace_id, domain, metric_type, opts \\ []) do
    since = Keyword.get(opts, :since, days_ago(30))
    until = Keyword.get(opts, :until, DateTime.utc_now())
    limit = Keyword.get(opts, :limit, 1000)

    Repo.all(
      from(rm in __MODULE__,
        where: rm.workspace_id == ^workspace_id,
        where: rm.domain == ^domain,
        where: rm.metric_type == ^metric_type,
        where: rm.timestamp >= ^since,
        where: rm.timestamp <= ^until,
        order_by: [asc: rm.timestamp],
        limit: ^limit
      )
    )
  end

  @doc """
  Gets latest metric value for a domain.
  """
  @spec get_latest(binary(), String.t(), String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_latest(workspace_id, domain, metric_type) do
    query =
      from(rm in __MODULE__,
        where: rm.workspace_id == ^workspace_id,
        where: rm.domain == ^domain,
        where: rm.metric_type == ^metric_type,
        order_by: [desc: rm.timestamp],
        limit: 1
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      metric -> {:ok, metric}
    end
  end

  @doc """
  Calculates trend for a metric.
  Returns :improving, :stable, or :degrading based on recent vs older values.
  """
  @spec calculate_trend(binary(), String.t(), String.t(), keyword()) ::
          {:ok, atom()} | {:error, :insufficient_data}
  def calculate_trend(workspace_id, domain, metric_type, opts \\ []) do
    days = Keyword.get(opts, :days, 30)
    threshold = Keyword.get(opts, :threshold, 0.05)

    metrics = get_history(workspace_id, domain, metric_type, since: days_ago(days))

    case length(metrics) do
      n when n < 2 ->
        {:error, :insufficient_data}

      _ ->
        # Split into older and recent halves
        midpoint = div(length(metrics), 2)
        {older, recent} = Enum.split(metrics, midpoint)

        older_avg = average_value(older)
        recent_avg = average_value(recent)

        diff = recent_avg - older_avg

        trend =
          cond do
            # Lower scores are better
            diff < -threshold -> :improving
            diff > threshold -> :degrading
            true -> :stable
          end

        {:ok, trend}
    end
  end

  @doc """
  Gets aggregated statistics for metrics.
  """
  @spec get_stats(binary(), String.t(), String.t(), keyword()) :: map()
  def get_stats(workspace_id, domain, metric_type, opts \\ []) do
    since = Keyword.get(opts, :since, days_ago(30))

    query =
      from(rm in __MODULE__,
        where: rm.workspace_id == ^workspace_id,
        where: rm.domain == ^domain,
        where: rm.metric_type == ^metric_type,
        where: rm.timestamp >= ^since
      )

    stats_query =
      from(rm in query,
        select: %{
          count: count(rm.id),
          min: min(rm.value),
          max: max(rm.value),
          avg: avg(rm.value),
          stddev: fragment("stddev(?)", rm.value)
        }
      )

    Repo.one(stats_query) ||
      %{
        count: 0,
        min: nil,
        max: nil,
        avg: nil,
        stddev: nil
      }
  end

  @doc """
  Prunes old metrics beyond retention period.
  """
  @spec prune_old(binary(), integer()) :: {integer(), nil | [term()]}
  def prune_old(workspace_id, days_to_keep \\ 180) do
    cutoff = days_ago(days_to_keep)

    Repo.delete_all(
      from(rm in __MODULE__,
        where: rm.workspace_id == ^workspace_id,
        where: rm.timestamp < ^cutoff
      )
    )
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp days_ago(days) do
    DateTime.add(DateTime.utc_now(), -days * 24 * 60 * 60, :second)
  end

  defp average_value(metrics) when metrics == [], do: 0.0

  defp average_value(metrics) do
    sum = Enum.reduce(metrics, 0.0, fn m, acc -> acc + m.value end)
    sum / length(metrics)
  end
end
