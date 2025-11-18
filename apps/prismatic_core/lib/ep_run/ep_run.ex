defmodule EpRun.V1 do
  @moduledoc """
  Version 1 of the EpRun data structure for orchestrating epistemic reasoning runs.

  Represents a complete epistemic reasoning session with all components:
  intermediate representation, scoring, claims, timeline, artifacts, and metrics.
  All instances must be created through the smart constructor `new/1` to ensure
  data integrity and invariant validation.
  """

  import EpRun.Guards

  alias EpRun.Error
  alias IR.V1, as: IR
  alias NablaScore.V1, as: NablaScore
  alias Claim.V1, as: Claim
  alias EpEvent.V1, as: EpEvent
  alias Artifact.V1, as: Artifact
  alias Metrics.V1, as: Metrics

  @enforce_keys [:run_id, :ir, :scores, :claims, :timeline, :artifacts, :metrics]
  defstruct [:run_id, :ir, :scores, :claims, :timeline, :artifacts, :metrics]

  @type t :: %__MODULE__{
          run_id: String.t(),
          ir: IR.t(),
          scores: %{String.t() => NablaScore.t()},
          claims: %{top: [Claim.t()], all: [Claim.t()]},
          timeline: [EpEvent.t()],
          artifacts: [Artifact.t()],
          metrics: Metrics.t()
        }

  @doc """
  Smart constructor for EpRun.V1.

  Validates all fields and ensures invariants:
  - run_id must be a non-empty binary string
  - ir must be a valid IR.V1 struct
  - scores must be a map of node_id -> NablaScore.V1
  - claims must have :top and :all keys with Claim.V1 lists
  - timeline must be a list of valid EpEvent.V1 structs in chronological order
  - artifacts must be a list of valid Artifact.V1 structs
  - metrics must be a valid Metrics.V1 struct
  - metrics.coverage_pct is automatically derived from IR and scores
  - timeline events must be strictly monotonic

  ## Examples

      iex> {:ok, node1} = IRNode.V1.new(%{id: "n1", kind: :query, text: "Q1"})
      iex> {:ok, node2} = IRNode.V1.new(%{id: "n2", kind: :evidence, text: "E1"})
      iex> {:ok, ir} = IR.V1.new([node1, node2], [])
      iex> {:ok, score1} = NablaScore.V1.new(%{confidence: 0.8, rubric: "r1", justification: "j1"})
      iex> {:ok, claim1} = Claim.V1.new(%{id: "c1", statement: "s1", confidence: 0.8})
      iex> {:ok, event1} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, event2} = EpEvent.V1.new(%{ts_mono: 2000, stage: :finalized})
      iex> {:ok, artifact1} = Artifact.V1.markdown("report.md", "# Report")
      iex> {:ok, metrics} = Metrics.V1.new(%{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 1.0})
      iex> EpRun.V1.new(%{
      ...>   run_id: "run_001",
      ...>   ir: ir,
      ...>   scores: %{"n1" => score1},
      ...>   claims: %{top: [claim1], all: [claim1]},
      ...>   timeline: [event1, event2],
      ...>   artifacts: [artifact1],
      ...>   metrics: metrics
      ...> })
      iex> match?({:ok, %EpRun.V1{run_id: "run_001"}}, EpRun.V1.new(%{run_id: "run_001", ir: ir, scores: %{"n1" => score1}, claims: %{top: [claim1], all: [claim1]}, timeline: [event1, event2], artifacts: [artifact1], metrics: metrics}))
      true

      iex> EpRun.V1.new(%{run_id: ""})
      {:error, {:invalid, :run_id, :empty}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, run_id} <- validate_run_id(attrs),
         {:ok, ir} <- validate_ir(attrs),
         {:ok, scores} <- validate_scores(attrs, ir),
         {:ok, claims} <- validate_claims(attrs),
         {:ok, timeline} <- validate_timeline(attrs),
         {:ok, artifacts} <- validate_artifacts(attrs),
         {:ok, metrics} <- validate_metrics(attrs, ir, scores) do
      ep_run = %__MODULE__{
        run_id: run_id,
        ir: ir,
        scores: scores,
        claims: claims,
        timeline: timeline,
        artifacts: artifacts,
        metrics: metrics
      }

      {:ok, ep_run}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  @doc """
  Creates a minimal EpRun with required components and derived metrics.

  ## Examples

      iex> {:ok, node1} = IRNode.V1.new(%{id: "n1", kind: :query, text: "Q1"})
      iex> {:ok, ir} = IR.V1.new([node1], [])
      iex> {:ok, claim1} = Claim.V1.new(%{id: "c1", statement: "s1", confidence: 0.8})
      iex> {:ok, event1} = EpEvent.V1.new(%{ts_mono: 1000, stage: :planned})
      iex> {:ok, event2} = EpEvent.V1.new(%{ts_mono: 2000, stage: :finalized})
      iex> {:ok, %EpRun.V1{run_id: "run_001"}} = EpRun.V1.create_minimal("run_001", ir, [claim1], [event1, event2])
      iex> true
      true
  """
  @spec create_minimal(String.t(), IR.t(), [Claim.t()], [EpEvent.t()]) ::
          {:ok, t()} | {:error, Error.ep_error()}
  @spec create_minimal(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_minimal(run_id, ir, claims, timeline) do
    with {:ok, sorted_claims} <- sort_and_validate_claims(claims),
         {:ok, derived_metrics} <- derive_metrics_from_timeline(timeline, ir, sorted_claims) do
      new(%{
        run_id: run_id,
        ir: ir,
        scores: %{},
        claims: %{top: Enum.take(sorted_claims, 3), all: sorted_claims},
        timeline: timeline,
        artifacts: [],
        metrics: derived_metrics
      })
    end
  end

  @doc """
  Adds an artifact to the run.

  ## Examples

      # Example would require a valid run instance
      true
  """
  @spec add_artifact(t(), Artifact.t()) :: {:ok, t()} | {:error, Error.ep_error()}
  def add_artifact(%__MODULE__{artifacts: artifacts} = run, %Artifact{} = artifact) do
    updated_run = %{run | artifacts: artifacts ++ [artifact]}
    {:ok, updated_run}
  end

  @spec add_artifact(term(), term()) :: term()
  def add_artifact(%__MODULE__{}, _artifact) do
    {:error, Error.invalid(:artifact, :invalid_type)}
  end

  @doc """
  Updates the run with new scores and recalculates derived metrics.

  ## Examples

      # Example would require a valid run instance
      true
  """
  @spec update_scores(t(), %{String.t() => NablaScore.t()}) :: {:ok, t()} | {:error, Error.ep_error()}
  def update_scores(%__MODULE__{} = run, new_scores) when is_map(new_scores) do
    with :ok <- validate_scores_for_ir(new_scores, run.ir),
         {:ok, updated_metrics} <- recalculate_metrics(run, new_scores) do
      updated_run = %{run | scores: new_scores, metrics: updated_metrics}
      {:ok, updated_run}
    end
  end

  @spec update_scores(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_scores(%__MODULE__{}, _scores) do
    {:error, Error.invalid(:scores, :not_map)}
  end

  @doc """
  Gets the current stage of the epistemic run from the latest timeline event.

  ## Examples

      # Example would require a valid run instance
      true
  """
  @spec current_stage(t()) :: atom() | nil
  def current_stage(%__MODULE__{timeline: []}) do
    nil
  end

  @spec current_stage(term()) :: term()
  def current_stage(%__MODULE__{timeline: timeline}) do
    timeline
    |> EpEvent.sort_by_time()
    |> List.last()
    |> Map.get(:stage)
  end

  @doc """
  Gets the total duration of the epistemic run in milliseconds.

  ## Examples

      # Example would require a valid run instance
      true
  """
  @spec total_duration_ms(t()) :: non_neg_integer()
  def total_duration_ms(%__MODULE__{timeline: timeline}) when length(timeline) < 2 do
    0
  end

  @spec total_duration_ms(term()) :: term()
  def total_duration_ms(%__MODULE__{timeline: timeline}) do
    sorted = EpEvent.sort_by_time(timeline)
    start_event = List.first(sorted)
    end_event = List.last(sorted)
    EpEvent.duration_ms(start_event, end_event)
  end

  @doc """
  Validates that the run meets minimum quality criteria.

  ## Examples

      # Example would require a valid run instance
      true
  """
  @spec meets_quality_criteria?(t(), map()) :: boolean()
  def meets_quality_criteria?(%__MODULE__{} = run, criteria) when is_map(criteria) do
    node_count_ok = length(run.ir.nodes) >= Map.get(criteria, :min_nodes, 1)
    coverage_ok = run.metrics.coverage_pct >= Map.get(criteria, :min_coverage, 0.0)
    drift_ok = run.metrics.confidence_drift <= Map.get(criteria, :max_drift, 1.0)
    claims_ok = length(run.claims.all) >= Map.get(criteria, :min_claims, 1)

    node_count_ok and coverage_ok and drift_ok and claims_ok
  end

  def meets_quality_criteria?(_, _), do: false

  # Private validation functions

  @spec validate_run_id(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_run_id(%{run_id: run_id}) when is_valid_run_id(run_id) do
    {:ok, run_id}
  end

  defp validate_run_id(%{run_id: run_id}) when is_binary(run_id) do
    {:error, Error.invalid(:run_id, :empty)}
  end

  defp validate_run_id(%{run_id: _run_id}) do
    {:error, Error.invalid(:run_id, :not_binary)}
  end

  defp validate_run_id(%{}) do
    {:error, Error.invalid(:run_id, :missing)}
  end

  @spec validate_ir(map()) :: {:ok, IR.t()} | {:error, Error.ep_error()}
  defp validate_ir(%{ir: %IR{} = ir}) do
    {:ok, ir}
  end

  defp validate_ir(%{ir: _ir}) do
    {:error, Error.invalid(:ir, :invalid_type)}
  end

  defp validate_ir(%{}) do
    {:error, Error.invalid(:ir, :missing)}
  end

  @spec validate_scores(map(), IR.t()) :: {:ok, %{String.t() => NablaScore.t()}} | {:error, Error.ep_error()}
  defp validate_scores(%{scores: scores}, ir) when is_map(scores) do
    with :ok <- validate_all_scores_are_nabla(scores),
         :ok <- validate_scores_for_ir(scores, ir) do
      {:ok, scores}
    end
  end

  defp validate_scores(%{scores: _scores}, _ir) do
    {:error, Error.invalid(:scores, :not_map)}
  end

  defp validate_scores(%{}, _ir) do
    {:error, Error.invalid(:scores, :missing)}
  end

  @spec validate_all_scores_are_nabla(%{String.t() => term()}) :: :ok | {:error, Error.ep_error()}
  defp validate_all_scores_are_nabla(scores) do
    invalid_score = Enum.find(scores, fn {_key, value} -> not is_struct(value, NablaScore) end)

    case invalid_score do
      nil -> :ok
      {key, _value} -> {:error, Error.invalid(:scores, {:invalid_score_type, key})}
    end
  end

  @spec validate_scores_for_ir(%{String.t() => NablaScore.t()}, IR.t()) :: :ok | {:error, Error.ep_error()}
  defp validate_scores_for_ir(scores, ir) do
    node_ids = MapSet.new(IR.node_ids(ir))
    score_ids = MapSet.new(Map.keys(scores))

    invalid_score_id = Enum.find(score_ids, &(not MapSet.member?(node_ids, &1)))

    case invalid_score_id do
      nil -> :ok
      id -> {:error, Error.invalid(:scores, {:unknown_node_id, id})}
    end
  end

  @spec validate_claims(map()) :: {:ok, %{top: [Claim.t()], all: [Claim.t()]}} | {:error, Error.ep_error()}
  defp validate_claims(%{claims: %{top: top, all: all}}) when is_list(top) and is_list(all) do
    with :ok <- validate_all_claims_are_claim(top),
         :ok <- validate_all_claims_are_claim(all),
         :ok <- validate_claims_unique_ids(all),
         :ok <- validate_top_subset_of_all(top, all) do
      {:ok, %{top: top, all: all}}
    end
  end

  defp validate_claims(%{claims: claims}) when is_map(claims) do
    {:error, Error.invalid(:claims, :missing_keys)}
  end

  defp validate_claims(%{claims: _claims}) do
    {:error, Error.invalid(:claims, :not_map)}
  end

  defp validate_claims(%{}) do
    {:error, Error.invalid(:claims, :missing)}
  end

  @spec validate_all_claims_are_claim([term()]) :: :ok | {:error, Error.ep_error()}
  defp validate_all_claims_are_claim(claims) do
    if Enum.all?(claims, &is_struct(&1, Claim)) do
      :ok
    else
      {:error, Error.invalid(:claims, :invalid_claim_type)}
    end
  end

  @spec validate_claims_unique_ids([Claim.t()]) :: :ok | {:error, Error.ep_error()}
  defp validate_claims_unique_ids(claims) do
    if Claim.unique_ids?(claims) do
      :ok
    else
      {:error, Error.invalid(:claims, :duplicate_ids)}
    end
  end

  @spec validate_top_subset_of_all([Claim.t()], [Claim.t()]) :: :ok | {:error, Error.ep_error()}
  defp validate_top_subset_of_all(top_claims, all_claims) do
    all_ids = MapSet.new(all_claims, & &1.id)
    top_ids = MapSet.new(top_claims, & &1.id)

    if MapSet.subset?(top_ids, all_ids) do
      :ok
    else
      {:error, Error.invalid(:claims, :top_not_subset_of_all)}
    end
  end

  @spec validate_timeline(map()) :: {:ok, [EpEvent.t()]} | {:error, Error.ep_error()}
  defp validate_timeline(%{timeline: timeline}) when is_list(timeline) do
    with :ok <- validate_all_events_are_ep_event(timeline),
         :ok <- validate_timeline_monotonic(timeline) do
      {:ok, timeline}
    end
  end

  defp validate_timeline(%{timeline: _timeline}) do
    {:error, Error.invalid(:timeline, :not_list)}
  end

  defp validate_timeline(%{}) do
    {:error, Error.invalid(:timeline, :missing)}
  end

  @spec validate_all_events_are_ep_event([term()]) :: :ok | {:error, Error.ep_error()}
  defp validate_all_events_are_ep_event(events) do
    if Enum.all?(events, &is_struct(&1, EpEvent)) do
      :ok
    else
      {:error, Error.invalid(:timeline, :invalid_event_type)}
    end
  end

  @spec validate_timeline_monotonic([EpEvent.t()]) :: :ok | {:error, Error.ep_error()}
  defp validate_timeline_monotonic(timeline) do
    if EpEvent.timeline_valid?(timeline) do
      :ok
    else
      {:error, Error.invalid(:timeline, :non_monotonic)}
    end
  end

  @spec validate_artifacts(map()) :: {:ok, [Artifact.t()]} | {:error, Error.ep_error()}
  defp validate_artifacts(%{artifacts: artifacts}) when is_list(artifacts) do
    if Enum.all?(artifacts, &is_struct(&1, Artifact)) do
      {:ok, artifacts}
    else
      {:error, Error.invalid(:artifacts, :invalid_artifact_type)}
    end
  end

  defp validate_artifacts(%{artifacts: _artifacts}) do
    {:error, Error.invalid(:artifacts, :not_list)}
  end

  defp validate_artifacts(%{}) do
    {:error, Error.invalid(:artifacts, :missing)}
  end

  @spec validate_metrics(map(), IR.t(), %{String.t() => NablaScore.t()}) ::
          {:ok, Metrics.t()} | {:error, Error.ep_error()}
  defp validate_metrics(%{metrics: %Metrics{} = metrics}, ir, scores) do
    # Verify that coverage_pct matches the actual coverage
    expected_coverage = Metrics.calculate_coverage(map_size(scores), length(ir.nodes))

    if abs(metrics.coverage_pct - expected_coverage) < 0.001 do
      {:ok, metrics}
    else
      {:error, Error.invalid(:metrics, :coverage_mismatch)}
    end
  end

  defp validate_metrics(%{metrics: _metrics}, _ir, _scores) do
    {:error, Error.invalid(:metrics, :invalid_type)}
  end

  defp validate_metrics(%{}, _ir, _scores) do
    {:error, Error.invalid(:metrics, :missing)}
  end

  # Private helper functions

  @spec sort_and_validate_claims([Claim.t()]) :: {:ok, [Claim.t()]} | {:error, Error.ep_error()}
  defp sort_and_validate_claims(claims) when is_list(claims) do
    with :ok <- validate_all_claims_are_claim(claims),
         :ok <- validate_claims_unique_ids(claims) do
      sorted_claims = Claim.sort_by_confidence(claims)
      {:ok, sorted_claims}
    end
  end

  defp sort_and_validate_claims(_claims) do
    {:error, Error.invalid(:claims, :not_list)}
  end

  @spec derive_metrics_from_timeline([EpEvent.t()], IR.t(), [Claim.t()]) ::
          {:ok, Metrics.t()} | {:error, Error.ep_error()}
  defp derive_metrics_from_timeline(timeline, _ir, claims) do
    case timeline do
      [] ->
        Metrics.zero()

      [_single_event] ->
        Metrics.new(%{
          time_to_truth_ms: 0,
          confidence_drift: 0.0,
          coverage_pct: 0.0
        })

      _ ->
        sorted = EpEvent.sort_by_time(timeline)
        start_event = List.first(sorted)
        end_event = List.last(sorted)

        time_ms = Metrics.time_to_truth(start_event, end_event)

        # Calculate confidence drift from claims
        confidences = Enum.map(claims, & &1.confidence)
        initial_conf = if Enum.empty?(confidences), do: 0.0, else: Enum.max(confidences)
        final_conf = if Enum.empty?(confidences), do: 0.0, else: Enum.min(confidences)
        drift = Metrics.calculate_drift(initial_conf, final_conf)

        Metrics.new(%{
          time_to_truth_ms: time_ms,
          confidence_drift: drift,
          coverage_pct: 0.0
        })
    end
  end

  @spec recalculate_metrics(t(), %{String.t() => NablaScore.t()}) :: {:ok, Metrics.t()} | {:error, Error.ep_error()}
  defp recalculate_metrics(run, new_scores) do
    coverage_pct = Metrics.calculate_coverage(map_size(new_scores), length(run.ir.nodes))

    Metrics.new(%{
      time_to_truth_ms: run.metrics.time_to_truth_ms,
      confidence_drift: run.metrics.confidence_drift,
      coverage_pct: coverage_pct
    })
  end
end
