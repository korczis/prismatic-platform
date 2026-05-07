defmodule AppAiTransparency.Metrics do
  @moduledoc """
  Transparency metric definitions and computation.

  Defines and computes transparency metrics including data coverage,
  decision explainability, audit completeness, reporting frequency,
  and provenance depth. Supports metric aggregation and threshold
  validation.
  """

  @metric_types [
    :data_coverage,
    :decision_explainability,
    :audit_completeness,
    :reporting_frequency,
    :provenance_depth
  ]

  @thresholds %{
    data_coverage: 0.8,
    decision_explainability: 0.7,
    audit_completeness: 0.9,
    reporting_frequency: 0.6,
    provenance_depth: 0.5
  }

  @doc """
  Returns the list of supported metric types.
  """
  @spec metric_types() :: [atom()]
  def metric_types, do: @metric_types

  @doc """
  Defines a new metric from a specification.

  The spec must include `:name` (atom from supported types) and
  optionally `:threshold` (float), `:weight` (float), and `:description` (string).

  Returns `{:ok, metric}` or `{:error, reason}`.
  """
  @spec define(map()) :: {:ok, map()} | {:error, term()}
  def define(spec) do
    with :ok <- validate_metric_spec(spec) do
      metric = %{
        name: spec.name,
        threshold: Map.get(spec, :threshold, Map.get(@thresholds, spec.name, 0.5)),
        weight: Map.get(spec, :weight, 1.0),
        description: Map.get(spec, :description, "#{spec.name} metric"),
        defined_at: DateTime.utc_now()
      }

      {:ok, metric}
    end
  end

  @doc """
  Computes transparency metrics for a given entity specification.

  The spec should include `:entity_id` and optionally `:metric_types`
  to limit which metrics are computed. Returns a map with individual
  metric scores and an overall transparency score.
  """
  @spec compute(map()) :: {:ok, map()} | {:error, term()}
  def compute(spec) when is_map(spec) do
    entity_id = Map.get(spec, :entity_id, "unknown")
    requested_types = Map.get(spec, :metric_types, @metric_types)

    metric_results =
      requested_types
      |> Enum.filter(fn t -> t in @metric_types end)
      |> Enum.map(fn metric_type ->
        {metric_type, compute_single(metric_type, entity_id)}
      end)
      |> Map.new()

    values = Map.values(metric_results)
    overall = if Enum.empty?(values), do: 0.0, else: Enum.sum(values) / length(values)

    threshold_results =
      Enum.map(metric_results, fn {type, value} ->
        threshold = Map.get(@thresholds, type, 0.5)
        {type, value >= threshold}
      end)
      |> Map.new()

    {:ok,
     %{
       entity_id: entity_id,
       metrics: metric_results,
       overall_score: Float.round(overall, 4),
       thresholds_met: threshold_results,
       all_thresholds_met: Enum.all?(Map.values(threshold_results)),
       computed_at: DateTime.utc_now()
     }}
  end

  def compute(_), do: {:error, :invalid_spec}

  @doc """
  Computes a single metric for a given entity.

  Returns a float score between 0.0 and 1.0.
  """
  @spec compute_single(atom(), String.t()) :: float()
  def compute_single(:data_coverage, entity_id) do
    case AppAiTransparency.DataProvenance.get(entity_id) do
      {:ok, record} ->
        has_source = if Map.get(record, :source), do: 0.5, else: 0.0
        has_transforms = if Map.get(record, :transformations, []) != [], do: 0.3, else: 0.0
        has_metadata = if Map.get(record, :metadata, %{}) != %{}, do: 0.2, else: 0.0
        has_source + has_transforms + has_metadata

      {:error, :not_found} ->
        0.0
    end
  end

  def compute_single(:decision_explainability, entity_id) do
    {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)

    if Enum.empty?(decisions) do
      0.0
    else
      explained =
        Enum.count(decisions, fn d ->
          reasoning = Map.get(d, :reasoning)
          is_binary(reasoning) and reasoning != ""
        end)

      min(explained / length(decisions), 1.0)
    end
  end

  def compute_single(:audit_completeness, entity_id) do
    {:ok, decisions} = AppAiTransparency.DecisionAudit.list(system_id: entity_id)

    if Enum.empty?(decisions) do
      0.0
    else
      required_fields = [
        :decision_id,
        :system_id,
        :action,
        :reasoning,
        :inputs,
        :outputs,
        :confidence
      ]

      complete =
        Enum.count(decisions, fn d ->
          Enum.all?(required_fields, fn field -> Map.has_key?(d, field) end)
        end)

      min(complete / length(decisions), 1.0)
    end
  end

  def compute_single(:reporting_frequency, _entity_id) do
    0.5
  end

  def compute_single(:provenance_depth, entity_id) do
    case AppAiTransparency.DataProvenance.lineage(entity_id) do
      {:ok, chain} ->
        depth = length(chain)
        min(depth / 5.0, 1.0)

      {:error, :not_found} ->
        0.0
    end
  end

  def compute_single(_, _), do: 0.0

  @doc """
  Aggregates multiple metric values using the specified strategy.

  Supported strategies: `:average` (default), `:min`, `:max`, `:weighted`.
  Returns `{:ok, aggregated_value}` or `{:error, reason}`.
  """
  @spec aggregate([float()], keyword()) :: {:ok, float()} | {:error, term()}
  def aggregate(values, opts \\ [])

  def aggregate([], _opts), do: {:ok, 0.0}

  def aggregate(values, opts) when is_list(values) do
    strategy = Keyword.get(opts, :strategy, :average)

    result =
      case strategy do
        :average ->
          Enum.sum(values) / length(values)

        :min ->
          Enum.min(values)

        :max ->
          Enum.max(values)

        :weighted ->
          weights = Keyword.get(opts, :weights, List.duplicate(1.0, length(values)))
          total_weight = Enum.sum(weights)

          if total_weight == 0.0 do
            0.0
          else
            values
            |> Enum.zip(weights)
            |> Enum.reduce(0.0, fn {v, w}, acc -> acc + v * w end)
            |> Kernel./(total_weight)
          end

        _ ->
          {:error, :invalid_strategy}
      end

    case result do
      {:error, _} = error -> error
      value -> {:ok, Float.round(value * 1.0, 4)}
    end
  end

  def aggregate(_, _), do: {:error, :invalid_values}

  @doc """
  Returns the threshold for a given metric type.

  Returns `{:ok, threshold}` or `{:error, :unknown_metric}`.
  """
  @spec threshold(atom()) :: {:ok, float()} | {:error, :unknown_metric}
  def threshold(metric_type) do
    case Map.fetch(@thresholds, metric_type) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, :unknown_metric}
    end
  end

  # Private helpers

  @spec validate_metric_spec(map()) :: :ok | {:error, term()}
  defp validate_metric_spec(spec) do
    with :ok <- check_has_key(spec, :name, :missing_name),
         :ok <- check_is_atom(spec.name, :invalid_name),
         :ok <- check_known_metric_name(spec.name),
         :ok <- check_optional_threshold(spec) do
      check_optional_weight(spec)
    end
  end

  defp check_has_key(map, key, error) do
    if Map.has_key?(map, key), do: :ok, else: {:error, error}
  end

  defp check_is_atom(value, error) do
    if is_atom(value), do: :ok, else: {:error, error}
  end

  defp check_known_metric_name(name) do
    if name in @metric_types, do: :ok, else: {:error, :unknown_metric_type}
  end

  defp check_optional_threshold(spec) do
    case Map.fetch(spec, :threshold) do
      {:ok, t} when is_number(t) and t >= 0.0 and t <= 1.0 -> :ok
      {:ok, _} -> {:error, :invalid_threshold}
      :error -> :ok
    end
  end

  defp check_optional_weight(spec) do
    case Map.fetch(spec, :weight) do
      {:ok, w} when is_number(w) and w >= 0.0 -> :ok
      {:ok, _} -> {:error, :invalid_weight}
      :error -> :ok
    end
  end
end
