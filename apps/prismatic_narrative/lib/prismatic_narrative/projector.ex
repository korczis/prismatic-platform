defmodule PrismaticNarrative.Projector do
  @moduledoc """
  Temporal projection of narrative trajectories.

  The Projector extends narratives forward in time while maintaining stability
  bounds and detecting potential divergence points. It does NOT predict the
  future - it identifies the range of coherent continuations.

  ## Projection Philosophy

  Narrative projection follows uncertainty-preserving principles:

  1. **Confidence Decay**: Certainty naturally diminishes over time
  2. **Branch Points**: Multiple valid futures are identified, not suppressed
  3. **Stability Bounds**: Projections terminate when stability falls below threshold
  4. **No Determinism**: Future states remain probabilistic distributions

  ## Projection Types

  - **Linear**: Single trajectory with decay
  - **Branching**: Multiple divergent trajectories
  - **Convergent**: Trajectories that might reconverge
  - **Bounded**: Projection to specific endpoints

  ## Safety Constraints

  The Projector deliberately:
  - Does not persist projections
  - Does not suppress low-probability branches
  - Does not claim predictive accuracy
  - Maintains uncertainty throughout

  """

  alias PrismaticNarrative.Composer

  @type narrative :: Composer.narrative()
  @type timeline :: {:relative, {integer(), time_unit()}} | {:absolute, DateTime.t()} | {:until_divergence, float()}
  @type time_unit :: :seconds | :minutes | :hours | :days | :weeks | :months
  @type projection :: %{
          id: String.t(),
          source_narrative_id: String.t(),
          projected_at: DateTime.t(),
          timeline: timeline(),
          trajectories: list(trajectory()),
          stability: float(),
          divergence_points: list(divergence_point()),
          metadata: map()
        }
  @type trajectory :: %{
          id: String.t(),
          elements: list(Composer.narrative_element()),
          probability: float(),
          stability_curve: list({DateTime.t(), float()})
        }
  @type divergence_point :: %{
          at: DateTime.t(),
          trajectories: list(String.t()),
          cause: atom(),
          magnitude: float()
        }
  @type projection_opts :: [
          confidence_decay: float(),
          stability_threshold: float(),
          branch_on_divergence: boolean(),
          max_branches: non_neg_integer()
        ]

  @default_confidence_decay 0.95
  @default_stability_threshold 0.3
  @default_branch_on_divergence true
  @default_max_branches 3

  @doc """
  Project a narrative forward in time.

  Creates temporal projections while tracking stability and identifying
  potential divergence points.

  ## Parameters

  - `narrative` - Source narrative to project
  - `timeline` - Projection target specification
  - `opts` - Projection options

  ## Returns

  - `{:ok, projection}` - Projection with trajectories
  - `{:error, reason}` - Projection failed

  ## Examples

      iex> {:ok, projection} = PrismaticNarrative.Projector.project(
      ...>   narrative,
      ...>   {:relative, {7, :days}}
      ...> )
      iex> projection.stability
      0.75

  """
  @spec project(narrative(), timeline(), projection_opts()) ::
          {:ok, projection()} | {:error, term()}
  def project(narrative, timeline, opts \\ [])

  def project(narrative, timeline, opts) when is_map(narrative) do
    with :ok <- validate_narrative(narrative),
         {:ok, steps} <- calculate_projection_steps(timeline),
         {:ok, initial_state} <- extract_initial_state(narrative),
         {:ok, trajectories} <- generate_trajectories(initial_state, steps, opts),
         {:ok, divergence_points} <- identify_divergence_points(trajectories),
         {:ok, stability} <- calculate_overall_stability(trajectories) do
      projection = %{
        id: generate_projection_id(),
        source_narrative_id: Map.get(narrative, :id, "unknown"),
        projected_at: DateTime.utc_now(),
        timeline: timeline,
        trajectories: trajectories,
        stability: stability,
        divergence_points: divergence_points,
        metadata: %{
          opts: opts,
          step_count: length(steps),
          trajectory_count: length(trajectories)
        }
      }

      {:ok, projection}
    end
  end

  def project(_, _, _), do: {:error, :invalid_narrative}

  @doc """
  Calculate stability at a specific point in the projection.

  ## Examples

      iex> {:ok, stability} = PrismaticNarrative.Projector.stability_at(
      ...>   projection,
      ...>   DateTime.utc_now()
      ...> )
      iex> stability
      0.82

  """
  @spec stability_at(projection(), DateTime.t()) :: {:ok, float()} | {:error, term()}
  def stability_at(projection, datetime) when is_map(projection) do
    trajectories = Map.get(projection, :trajectories, [])

    stabilities =
      trajectories
      |> Enum.flat_map(fn t ->
        curve = Map.get(t, :stability_curve, [])
        find_stability_at(curve, datetime)
      end)

    case stabilities do
      [] -> {:error, :no_stability_data}
      values -> {:ok, Enum.sum(values) / length(values)}
    end
  end

  def stability_at(_, _), do: {:error, :invalid_projection}

  @doc """
  Get the most likely trajectory from a projection.

  ## Examples

      iex> {:ok, trajectory} = PrismaticNarrative.Projector.most_likely(projection)
      iex> trajectory.probability
      0.6

  """
  @spec most_likely(projection()) :: {:ok, trajectory()} | {:error, term()}
  def most_likely(projection) when is_map(projection) do
    trajectories = Map.get(projection, :trajectories, [])

    case Enum.max_by(trajectories, &Map.get(&1, :probability, 0), fn -> nil end) do
      nil -> {:error, :no_trajectories}
      trajectory -> {:ok, trajectory}
    end
  end

  def most_likely(_), do: {:error, :invalid_projection}

  @doc """
  Check if projection has significant divergence.

  ## Examples

      iex> PrismaticNarrative.Projector.has_divergence?(projection, 0.3)
      true

  """
  @spec has_divergence?(projection(), float()) :: boolean()
  def has_divergence?(projection, threshold) when is_map(projection) do
    divergence_points = Map.get(projection, :divergence_points, [])

    Enum.any?(divergence_points, fn dp ->
      Map.get(dp, :magnitude, 0) >= threshold
    end)
  end

  def has_divergence?(_, _), do: false

  # Private implementation

  @spec validate_narrative(map()) :: :ok | {:error, term()}
  defp validate_narrative(narrative) do
    cond do
      not Map.has_key?(narrative, :primary_line) ->
        {:error, :missing_primary_line}

      Enum.empty?(Map.get(narrative, :primary_line, [])) ->
        {:error, :empty_primary_line}

      true ->
        :ok
    end
  end

  @spec calculate_projection_steps(timeline()) :: {:ok, list(DateTime.t())} | {:error, term()}
  defp calculate_projection_steps({:relative, {amount, unit}}) do
    now = DateTime.utc_now()
    step_count = calculate_step_count(amount, unit)

    steps =
      0..step_count
      |> Enum.map(fn i ->
        advance_time(now, {i * div(amount, max(step_count, 1)), unit})
      end)

    {:ok, steps}
  end

  defp calculate_projection_steps({:absolute, target_datetime}) do
    now = DateTime.utc_now()
    diff_seconds = DateTime.diff(target_datetime, now, :second)

    if diff_seconds <= 0 do
      {:error, :target_in_past}
    else
      step_count = min(100, max(10, div(diff_seconds, 3600)))
      step_size = div(diff_seconds, step_count)

      steps =
        0..step_count
        |> Enum.map(fn i ->
          DateTime.add(now, i * step_size, :second)
        end)

      {:ok, steps}
    end
  end

  defp calculate_projection_steps({:until_divergence, threshold}) do
    # Generate steps until divergence exceeds threshold (max 100)
    now = DateTime.utc_now()

    steps =
      0..100
      |> Enum.map(fn i ->
        DateTime.add(now, i * 86_400, :second)
      end)

    {:ok, [{:dynamic, threshold, steps}]}
  end

  defp calculate_projection_steps(_), do: {:error, :invalid_timeline}

  defp calculate_step_count(amount, unit) do
    base_steps =
      case unit do
        :seconds -> max(10, min(amount, 100))
        :minutes -> max(10, min(amount, 100))
        :hours -> max(10, min(amount * 2, 100))
        :days -> max(10, min(amount * 4, 100))
        :weeks -> max(10, min(amount * 7, 100))
        :months -> max(10, min(amount * 10, 100))
      end

    base_steps
  end

  defp advance_time(datetime, {0, _}), do: datetime

  defp advance_time(datetime, {amount, unit}) do
    seconds =
      case unit do
        :seconds -> amount
        :minutes -> amount * 60
        :hours -> amount * 3600
        :days -> amount * 86_400
        :weeks -> amount * 86_400 * 7
        :months -> amount * 86_400 * 30
      end

    DateTime.add(datetime, seconds, :second)
  end

  @spec extract_initial_state(narrative()) :: {:ok, map()}
  defp extract_initial_state(narrative) do
    primary_line = Map.get(narrative, :primary_line, [])

    latest_element =
      primary_line
      |> Enum.max_by(
        fn e -> Map.get(e, :temporal_marker, DateTime.utc_now()) end,
        DateTime,
        fn -> List.last(primary_line) || %{} end
      )

    state = %{
      base_confidence: Map.get(latest_element, :confidence, 0.5),
      content: Map.get(latest_element, :content, %{}),
      type: Map.get(latest_element, :type, :unknown),
      alternatives_count: length(Map.get(narrative, :alternatives, []))
    }

    {:ok, state}
  end

  @spec generate_trajectories(map(), list(), keyword()) :: {:ok, list(trajectory())}
  defp generate_trajectories(initial_state, steps, opts) do
    confidence_decay = Keyword.get(opts, :confidence_decay, @default_confidence_decay)
    stability_threshold = Keyword.get(opts, :stability_threshold, @default_stability_threshold)
    branch_on_divergence = Keyword.get(opts, :branch_on_divergence, @default_branch_on_divergence)
    max_branches = Keyword.get(opts, :max_branches, @default_max_branches)

    # Handle dynamic steps
    actual_steps =
      case steps do
        [{:dynamic, _threshold, step_list}] -> step_list
        _ -> steps
      end

    # Generate primary trajectory
    primary = generate_single_trajectory(initial_state, actual_steps, confidence_decay, 1.0)

    trajectories =
      if branch_on_divergence and initial_state.alternatives_count > 0 do
        # Generate alternative trajectories with reduced probability
        alt_count = min(max_branches - 1, initial_state.alternatives_count)
        alt_probability = (1.0 - primary.probability) / max(alt_count, 1)

        alternatives =
          1..alt_count
          |> Enum.map(fn i ->
            modified_state = %{initial_state | base_confidence: initial_state.base_confidence * 0.8}
            traj = generate_single_trajectory(modified_state, actual_steps, confidence_decay, alt_probability)
            %{traj | id: "traj_alt_#{i}"}
          end)

        [primary | alternatives]
        |> Enum.filter(fn t ->
          # Only keep trajectories above stability threshold
          final_stability =
            t.stability_curve
            |> List.last()
            |> case do
              {_, s} -> s
              _ -> 0
            end

          final_stability >= stability_threshold
        end)
      else
        [primary]
      end

    {:ok, trajectories}
  end

  defp generate_single_trajectory(initial_state, steps, decay, base_probability) do
    {elements, stability_curve} =
      steps
      |> Enum.with_index()
      |> Enum.map_reduce([], fn {step_time, index}, acc ->
        confidence = initial_state.base_confidence * :math.pow(decay, index)
        stability = confidence * (1.0 - index / (length(steps) * 2))

        element = %{
          id: "proj_#{index}",
          type: :projected,
          content: %{
            projected_from: initial_state.content,
            step: index,
            decay_applied: :math.pow(decay, index)
          },
          confidence: Float.round(confidence, 4),
          source_ref: nil,
          temporal_marker: step_time
        }

        curve_point = {step_time, Float.round(stability, 4)}
        {element, acc ++ [curve_point]}
      end)

    %{
      id: "traj_primary",
      elements: elements,
      probability: base_probability,
      stability_curve: stability_curve
    }
  end

  @spec identify_divergence_points(list(trajectory())) :: {:ok, list(divergence_point())}
  defp identify_divergence_points(trajectories) when length(trajectories) <= 1 do
    {:ok, []}
  end

  defp identify_divergence_points(trajectories) do
    # Find points where trajectories significantly diverge
    primary = List.first(trajectories)
    others = Enum.drop(trajectories, 1)

    divergence_points =
      primary.elements
      |> Enum.with_index()
      |> Enum.flat_map(fn {elem, index} ->
        # Compare confidence at this step across trajectories
        other_confidences =
          others
          |> Enum.map(fn t ->
            t.elements
            |> Enum.at(index, %{})
            |> Map.get(:confidence, 0)
          end)

        primary_confidence = elem.confidence
        avg_other = if length(other_confidences) > 0, do: Enum.sum(other_confidences) / length(other_confidences), else: 0
        diff = abs(primary_confidence - avg_other)

        if diff > 0.2 do
          [
            %{
              at: elem.temporal_marker,
              trajectories: Enum.map(trajectories, & &1.id),
              cause: :confidence_divergence,
              magnitude: Float.round(diff, 4)
            }
          ]
        else
          []
        end
      end)
      |> Enum.uniq_by(& &1.at)

    {:ok, divergence_points}
  end

  @spec calculate_overall_stability(list(trajectory())) :: {:ok, float()}
  defp calculate_overall_stability([]), do: {:ok, 0.0}

  defp calculate_overall_stability(trajectories) do
    # Weighted average of final stabilities
    weighted_sum =
      trajectories
      |> Enum.map(fn t ->
        final_stability =
          t.stability_curve
          |> List.last()
          |> case do
            {_, s} -> s
            _ -> 0
          end

        final_stability * t.probability
      end)
      |> Enum.sum()

    {:ok, Float.round(weighted_sum, 4)}
  end

  defp find_stability_at(curve, target_datetime) do
    # Find the closest stability value to the target datetime
    curve
    |> Enum.min_by(
      fn {dt, _stability} -> abs(DateTime.diff(dt, target_datetime, :second)) end,
      fn -> nil end
    )
    |> case do
      nil -> []
      {_, stability} -> [stability]
    end
  end

  defp generate_projection_id do
    "proj_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end
