defmodule PrismaticDd.Decision.WeightUpdater do
  @moduledoc """
  Converts `improvement_signals` from `PrismaticDd.Decision.Reconciliation`
  into concrete updates to the scoring engine's dimension weights.

  This is the module that turns the DD feedback loop from *observational*
  (we record that our weights were wrong) into *adaptive* (the next decision
  uses weights that are slightly less wrong).

  ## Design principles

  1. **Pure function.** `apply_signals/3` is deterministic and side-effect
     free. Given the same inputs it always produces the same outputs. No
     hidden state, no reading from ETS, no GenServer calls.

  2. **Bounded updates.** Every weight is clamped to `[@min_weight,
     @max_weight]` after each update. Any single reconciliation can move a
     weight by at most `learning_rate * magnitude`. This prevents a single
     outlier outcome from destroying the scoring profile.

  3. **Always renormalized.** The output weights always sum to exactly
     `1.0` (± float epsilon). Downstream `ScoringEngine.compute/2` assumes
     this invariant and we enforce it here.

  4. **Principled signal semantics.** Only signals with
     `category: :scoring` or `category: :evidence` touch dimension
     weights. `:confidence` signals target the confidence baseline and
     `:hypothesis` signals target prior distributions — both live
     elsewhere. This module deliberately ignores them.

  5. **No silent drift.** Signals that cannot be mapped to a known weight
     dimension are reported in the return value as `unmapped_signals`
     rather than being silently dropped.

  ## Signal semantics

  | category    | direction     | target                     | effect on weights |
  |-------------|---------------|----------------------------|-------------------|
  | :scoring    | :recalibrate  | "overall_scoring_weights"  | pull toward uniform by `learning_rate * magnitude` |
  | :evidence   | :add_coverage | category name (e.g. "financial") | increase that dimension by `learning_rate * magnitude` |
  | :confidence | *             | *                          | ignored |
  | :hypothesis | *             | *                          | ignored |

  The rationale for `:evidence/:add_coverage`: if reality showed an outcome
  that we failed to predict because we had no negative evidence in a
  category, the scoring engine weighted that category too lightly. Next
  time, weight it more heavily.

  The rationale for `:scoring/:recalibrate/"overall_scoring_weights"`: if
  we were decisively wrong, we should reduce our confidence in the
  *shape* of the current weight profile and move it slightly toward
  uniform (where no dimension dominates). This is a regularizer against
  overfitting to a handful of historical cases.

  ## Examples

      iex> PrismaticDd.Decision.WeightUpdater.apply_signals(
      ...>   %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2},
      ...>   [],
      ...>   0.1
      ...> )
      %{
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2},
        changes: [],
        unmapped_signals: []
      }

  """

  @type weight_map :: %{legal: float(), financial: float(), integrity: float(), evidence: float()}
  @type signal :: %{
          required(:category) => atom(),
          required(:direction) => atom(),
          required(:target) => String.t(),
          required(:magnitude) => float(),
          optional(:reason) => String.t()
        }
  @type change :: %{
          dimension: atom(),
          before: float(),
          after: float(),
          delta: float(),
          reason: String.t()
        }
  @type result :: %{
          weights: weight_map(),
          changes: [change()],
          unmapped_signals: [signal()]
        }

  @min_weight 0.05
  @max_weight 0.70
  @known_dimensions [:legal, :financial, :integrity, :evidence]
  @default_learning_rate 0.10
  @uniform_weight 0.25

  @doc """
  Applies a list of improvement signals to a weight map and returns the
  updated weights, a change log, and the list of signals that could not
  be mapped to a weight dimension.

  Returns a map with three keys:

    * `:weights` — updated weight map, guaranteed to sum to 1.0 and to
      have every value in `[#{@min_weight}, #{@max_weight}]`
    * `:changes` — list of per-dimension change records, in application
      order. Empty if no signal touched any weight.
    * `:unmapped_signals` — signals that were neither applied nor
      ignored-by-category. These indicate either a bug in signal
      generation or a weight dimension that does not exist yet.

  The `learning_rate` parameter scales every applied magnitude. A rate
  of `0.0` is a no-op (useful for dry-runs). A rate of `1.0` applies
  magnitudes directly. The default of `#{@default_learning_rate}` is a
  conservative choice that survives at least 10 back-to-back misalignments
  before any weight saturates.

  ## Examples

      iex> signals = [%{category: :evidence, direction: :add_coverage, target: "financial", magnitude: 0.5, reason: "missed"}]
      iex> weights = %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      iex> result = PrismaticDd.Decision.WeightUpdater.apply_signals(weights, signals, 0.1)
      iex> result.weights.financial > weights.financial
      true
      iex> Float.round(Enum.sum(Map.values(result.weights)), 6)
      1.0

  """
  @spec apply_signals(weight_map(), [signal()], float()) :: result()
  def apply_signals(weights, signals, learning_rate \\ @default_learning_rate)
      when is_map(weights) and is_list(signals) and is_number(learning_rate) do
    initial = %{
      weights: ensure_known_dimensions(weights),
      changes: [],
      unmapped_signals: []
    }

    signals
    |> Enum.reduce(initial, fn signal, acc ->
      apply_signal(signal, acc, learning_rate)
    end)
    |> Map.update!(:weights, &clamp_and_renormalize/1)
    |> Map.update!(:changes, &Enum.reverse/1)
    |> Map.update!(:unmapped_signals, &Enum.reverse/1)
  end

  @doc """
  Converts a weight map into the keyword list shape expected by
  `PrismaticDd.Decision.ScoringEngine.compute/2`.

  ## Examples

      iex> PrismaticDd.Decision.WeightUpdater.to_scoring_opts(%{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2})
      [legal_weight: 0.3, financial_weight: 0.25, integrity_weight: 0.25, evidence_weight: 0.2]

  """
  @spec to_scoring_opts(weight_map()) :: keyword()
  def to_scoring_opts(weights) when is_map(weights) do
    [
      legal_weight: Map.get(weights, :legal, 0.30),
      financial_weight: Map.get(weights, :financial, 0.25),
      integrity_weight: Map.get(weights, :integrity, 0.25),
      evidence_weight: Map.get(weights, :evidence, 0.20)
    ]
  end

  @doc """
  The canonical default weight profile. Matches the hardcoded defaults
  in `PrismaticDd.Decision.ScoringEngine.compute/2` — kept in sync so
  that `apply_signals(default_weights(), [], _) == default_weights()`.
  """
  @spec default_weights() :: weight_map()
  def default_weights do
    %{legal: 0.30, financial: 0.25, integrity: 0.25, evidence: 0.20}
  end

  # ---------------------------------------------------------------------------
  # Signal dispatch
  # ---------------------------------------------------------------------------

  # :scoring/:recalibrate → pull all weights toward uniform
  defp apply_signal(
         %{category: :scoring, direction: :recalibrate, target: "overall_scoring_weights"} = sig,
         acc,
         learning_rate
       ) do
    magnitude = Map.get(sig, :magnitude, 0.0) * 1.0
    pull = magnitude * learning_rate
    reason = Map.get(sig, :reason, "scoring recalibration signal")

    {new_weights, changes} =
      Enum.reduce(@known_dimensions, {acc.weights, acc.changes}, fn dim, {ws, chs} ->
        before = Map.get(ws, dim, @uniform_weight)
        updated = before + (@uniform_weight - before) * pull
        updated = clamp(updated)

        change = %{
          dimension: dim,
          before: before,
          after: updated,
          delta: updated - before,
          reason: reason
        }

        {Map.put(ws, dim, updated), [change | chs]}
      end)

    %{acc | weights: new_weights, changes: changes}
  end

  # :evidence/:add_coverage with a known dimension target → bump that dim
  defp apply_signal(%{category: :evidence, direction: :add_coverage, target: target} = sig, acc, learning_rate) do
    case dimension_from_target(target) do
      {:ok, dim} ->
        bump_dimension(acc, dim, sig, learning_rate)

      :error ->
        %{acc | unmapped_signals: [sig | acc.unmapped_signals]}
    end
  end

  # :evidence/:increase_weight with a known dimension target → also bump
  defp apply_signal(%{category: :evidence, direction: :increase_weight, target: target} = sig, acc, learning_rate) do
    case dimension_from_target(target) do
      {:ok, dim} -> bump_dimension(acc, dim, sig, learning_rate)
      :error -> %{acc | unmapped_signals: [sig | acc.unmapped_signals]}
    end
  end

  # :evidence/:decrease_weight with a known dimension target → attenuate
  defp apply_signal(%{category: :evidence, direction: :decrease_weight, target: target} = sig, acc, learning_rate) do
    case dimension_from_target(target) do
      {:ok, dim} -> attenuate_dimension(acc, dim, sig, learning_rate)
      :error -> %{acc | unmapped_signals: [sig | acc.unmapped_signals]}
    end
  end

  # :confidence signals live elsewhere (confidence calibration layer) — ignore
  defp apply_signal(%{category: :confidence}, acc, _learning_rate), do: acc

  # :hypothesis signals live elsewhere (prior distributions) — ignore
  defp apply_signal(%{category: :hypothesis}, acc, _learning_rate), do: acc

  # Anything else is unmapped
  defp apply_signal(signal, acc, _learning_rate) when is_map(signal) do
    %{acc | unmapped_signals: [signal | acc.unmapped_signals]}
  end

  # ---------------------------------------------------------------------------
  # Dimension manipulation
  # ---------------------------------------------------------------------------

  defp bump_dimension(acc, dim, sig, learning_rate) do
    magnitude = Map.get(sig, :magnitude, 0.0) * 1.0
    reason = Map.get(sig, :reason, "evidence coverage gap")
    before = Map.get(acc.weights, dim, @uniform_weight)
    updated = clamp(before + magnitude * learning_rate)

    change = %{
      dimension: dim,
      before: before,
      after: updated,
      delta: updated - before,
      reason: reason
    }

    %{
      acc
      | weights: Map.put(acc.weights, dim, updated),
        changes: [change | acc.changes]
    }
  end

  defp attenuate_dimension(acc, dim, sig, learning_rate) do
    magnitude = Map.get(sig, :magnitude, 0.0) * 1.0
    reason = Map.get(sig, :reason, "evidence weight reduction")
    before = Map.get(acc.weights, dim, @uniform_weight)
    updated = clamp(before - magnitude * learning_rate)

    change = %{
      dimension: dim,
      before: before,
      after: updated,
      delta: updated - before,
      reason: reason
    }

    %{
      acc
      | weights: Map.put(acc.weights, dim, updated),
        changes: [change | acc.changes]
    }
  end

  # Map a signal target string to a weight dimension atom. We accept the
  # dimension name directly (e.g. "legal") as well as a few common
  # synonyms used in evidence categories.
  defp dimension_from_target(target) when is_binary(target) do
    case String.downcase(target) do
      "legal" -> {:ok, :legal}
      "financial" -> {:ok, :financial}
      "finance" -> {:ok, :financial}
      "integrity" -> {:ok, :integrity}
      "reputation" -> {:ok, :integrity}
      "evidence" -> {:ok, :evidence}
      "evidence_quality" -> {:ok, :evidence}
      _ -> :error
    end
  end

  defp dimension_from_target(_), do: :error

  # ---------------------------------------------------------------------------
  # Invariants
  # ---------------------------------------------------------------------------

  defp ensure_known_dimensions(weights) do
    Enum.reduce(@known_dimensions, weights, fn dim, acc ->
      Map.put_new(acc, dim, @uniform_weight)
    end)
    |> Map.take(@known_dimensions)
  end

  defp clamp_and_renormalize(weights) do
    # Iterative projection onto the feasible set:
    #   { w ∈ ℝ⁴ | w_i ∈ [min, max], Σw_i = 1 }
    #
    # A single "clamp then divide-by-sum" pass can produce weights
    # outside the bounds (clamping to min, then dividing by sum > 1, can
    # push a clamped value below min). We iterate until both invariants
    # hold or we hit the iteration cap, then fall back to uniform-on-fit
    # for the rare pathological case.
    clamped = Map.new(weights, fn {dim, w} -> {dim, clamp(w)} end)
    do_clamp_renormalize(clamped, 10)
  end

  defp do_clamp_renormalize(weights, 0), do: round_all(weights)

  defp do_clamp_renormalize(weights, iterations_left) do
    total = weights |> Map.values() |> Enum.sum()

    cond do
      total <= 0.0 ->
        # Degenerate: fall back to uniform rather than divide by zero.
        Map.new(@known_dimensions, fn dim -> {dim, @uniform_weight} end)

      abs(total - 1.0) < 1.0e-9 and all_in_bounds?(weights) ->
        round_all(weights)

      true ->
        renormalized =
          for {dim, w} <- weights, into: %{} do
            {dim, w / total}
          end

        reclamped = Map.new(renormalized, fn {dim, w} -> {dim, clamp(w)} end)

        if reclamped == weights do
          # Fixed point reached without full convergence — last-chance
          # uniform projection on dimensions that are not at their bounds.
          repair_residual(reclamped)
        else
          do_clamp_renormalize(reclamped, iterations_left - 1)
        end
    end
  end

  defp all_in_bounds?(weights) do
    Enum.all?(weights, fn {_dim, w} -> w >= @min_weight and w <= @max_weight end)
  end

  # When iteration cannot reach a fixed point (rare, only for adversarial
  # inputs where both mins and maxes are saturated), split the residual
  # evenly among free dimensions so the sum-to-1 invariant still holds.
  defp repair_residual(weights) do
    saturated =
      weights
      |> Enum.filter(fn {_d, w} -> w <= @min_weight + 1.0e-9 or w >= @max_weight - 1.0e-9 end)
      |> Map.new()

    free = Map.drop(weights, Map.keys(saturated))
    saturated_sum = saturated |> Map.values() |> Enum.sum()
    free_budget = 1.0 - saturated_sum

    free_count = map_size(free)

    fixed_free =
      if free_count == 0 do
        weights
      else
        share = free_budget / free_count
        # Clamp the share into the bounds so we don't re-violate.
        share = clamp(share)
        Map.new(free, fn {dim, _w} -> {dim, share} end)
      end

    Map.merge(saturated, fixed_free) |> round_all()
  end

  defp round_all(weights) do
    for {dim, w} <- weights, into: %{} do
      {dim, Float.round(w * 1.0, 6)}
    end
  end

  defp clamp(w) when is_float(w), do: w |> max(@min_weight) |> min(@max_weight)
  defp clamp(w) when is_integer(w), do: clamp(w * 1.0)
  defp clamp(_), do: @uniform_weight
end
