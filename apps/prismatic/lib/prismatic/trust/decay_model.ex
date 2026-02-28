defmodule Prismatic.Trust.DecayModel do
  @moduledoc """
  Trust decay model for epistemic consistency analysis.

  Models trust as a time-series function with exponential decay and
  contradiction accumulation penalties.

  ## Formula

      Trust(t) = Base_Trust × e^(-λt) × (1 - Σ contradictions / threshold)

  Where:
    - λ (decay_rate) = inherent trust erosion over time
    - t = elapsed time (in days)
    - contradictions = number of logical inconsistencies detected
    - threshold = tolerance level before trust collapse (default: 10)

  ## Trust Levels

  - **High trust**: 0.80 - 1.00 (strong consistency, few contradictions)
  - **Medium trust**: 0.50 - 0.79 (acceptable consistency, some minor contradictions)
  - **Low trust**: 0.20 - 0.49 (significant contradictions, declining reliability)
  - **Critical**: 0.00 - 0.19 (severe inconsistencies, trust breakdown)

  ## Usage

      # Calculate trust after 7 days with 3 contradictions
      trust = DecayModel.calculate_trust(
        initial_trust: 1.0,
        elapsed_days: 7,
        contradictions: 3
      )
      # => 0.662

      # Get trust level classification
      DecayModel.trust_level(trust)
      # => :medium
  """

  @default_initial_trust 1.0
  @default_decay_rate 0.05
  @default_contradiction_threshold 10.0

  @type trust_level :: :high | :medium | :low | :critical
  @type contradiction_severity :: :low | :medium | :high | :critical

  @type trust_params :: %{
          initial_trust: float(),
          elapsed_days: float(),
          contradictions: integer(),
          contradiction_severities: [contradiction_severity()],
          decay_rate: float(),
          threshold: float()
        }

  @doc """
  Calculates trust score over time with contradiction penalties.

  ## Parameters

    - :initial_trust - Starting trust value (default: 1.0)
    - :elapsed_days - Days since initial trust established
    - :contradictions - Number of contradictions detected
    - :contradiction_severities - List of severity levels (optional)
    - :decay_rate - Natural decay rate (default: 0.05)
    - :threshold - Contradiction tolerance (default: 10)

  ## Returns

  Float between 0.0 and 1.0 representing trust score.

  ## Examples

      iex> DecayModel.calculate_trust(initial_trust: 1.0, elapsed_days: 0, contradictions: 0)
      1.0

      iex> trust = DecayModel.calculate_trust(initial_trust: 1.0, elapsed_days: 7, contradictions: 3)
      iex> Float.round(trust, 3)
      0.662

      iex> DecayModel.calculate_trust(initial_trust: 1.0, elapsed_days: 30, contradictions: 8)
      0.065
  """
  @spec calculate_trust(trust_params()) :: float()
  def calculate_trust(params) do
    initial_trust = Map.get(params, :initial_trust) || @default_initial_trust
    elapsed_days = Map.get(params, :elapsed_days, 0)
    contradictions = Map.get(params, :contradictions, 0)
    severities = Map.get(params, :contradiction_severities) || []
    decay_rate = Map.get(params, :decay_rate) || @default_decay_rate
    threshold = Map.get(params, :threshold) || @default_contradiction_threshold

    # Natural exponential decay over time
    time_decay = :math.exp(-decay_rate * elapsed_days)

    # Weighted contradiction penalty
    weighted_contradictions = calculate_weighted_contradictions(contradictions, severities)
    contradiction_penalty = 1 - min(weighted_contradictions / threshold, 1.0)

    # Combined trust score (clamped to [0, 1])
    trust = initial_trust * time_decay * contradiction_penalty
    max(trust, 0.0) |> min(1.0)
  end

  @doc """
  Calculates trust shift delta between two time points.

  ## Parameters

    - trust_t1: Trust at time 1
    - trust_t2: Trust at time 2

  ## Returns

  Float between -1.0 and 1.0 representing trust change.
  Negative values indicate trust decline.

  ## Examples

      iex> DecayModel.trust_shift_delta(1.0, 0.8)
      -0.2

      iex> DecayModel.trust_shift_delta(0.5, 0.7)
      0.2
  """
  @spec trust_shift_delta(trust_t1 :: float(), trust_t2 :: float()) :: float()
  def trust_shift_delta(trust_t1, trust_t2) do
    (trust_t2 - trust_t1)
    |> max(-1.0)
    |> min(1.0)
  end

  @doc """
  Classifies trust score into level categories.

  ## Examples

      iex> DecayModel.trust_level(0.95)
      :high

      iex> DecayModel.trust_level(0.65)
      :medium

      iex> DecayModel.trust_level(0.35)
      :low

      iex> DecayModel.trust_level(0.1)
      :critical
  """
  @spec trust_level(trust :: float()) :: trust_level()
  def trust_level(trust) when trust >= 0.80, do: :high
  @spec trust_level(term()) :: term()
  def trust_level(trust) when trust >= 0.50, do: :medium
  @spec trust_level(term()) :: term()
  def trust_level(trust) when trust >= 0.20, do: :low
  def trust_level(_trust), do: :critical

  @doc """
  Calculates trust half-life (days until trust drops to 50%).

  Useful for understanding decay rate impact.

  ## Examples

      iex> DecayModel.trust_half_life(0.05)
      13.86

      iex> DecayModel.trust_half_life(0.1)
      6.93
  """
  @spec trust_half_life(decay_rate :: float()) :: float()
  def trust_half_life(decay_rate) do
    :math.log(2) / decay_rate
  end

  @doc """
  Projects trust forward in time with expected contradictions.

  ## Parameters

    - current_trust: Current trust score
    - days_forward: Days to project into future
    - expected_contradictions: Expected contradiction rate (per day)
    - opts: Options (decay_rate, threshold)

  ## Returns

  Projected trust score after specified days.

  ## Example

      iex> current_trust = 0.85
      iex> projected = DecayModel.project_trust_forward(current_trust, 14, 0.2)
      iex> Float.round(projected, 3)
      0.540
  """
  @spec project_trust_forward(
          current_trust :: float(),
          days_forward :: integer(),
          expected_contradictions :: float(),
          opts :: keyword()
        ) :: float()
  @spec project_trust_forward(term(), term(), term(), term()) :: term()
  def project_trust_forward(current_trust, days_forward, expected_contradictions, opts \\ []) do
    decay_rate = Keyword.get(opts, :decay_rate, @default_decay_rate)
    threshold = Keyword.get(opts, :threshold, @default_contradiction_threshold)

    # Calculate total expected contradictions
    total_contradictions = round(expected_contradictions * days_forward)

    calculate_trust(
      initial_trust: current_trust,
      elapsed_days: days_forward,
      contradictions: total_contradictions,
      decay_rate: decay_rate,
      threshold: threshold
    )
  end

  @doc """
  Calculates weighted contradictions considering severity levels.

  Severity weights:
  - :low - 0.5x
  - :medium - 1.0x
  - :high - 2.0x
  - :critical - 4.0x
  """
  @spec calculate_weighted_contradictions(
          count :: integer(),
          severities :: [contradiction_severity()]
        ) :: float()
  @spec calculate_weighted_contradictions(term(), term()) :: term()
  def calculate_weighted_contradictions(count, []) do
    # No severity data, assume all medium severity
    count * 1.0
  end

  @spec calculate_weighted_contradictions(term(), term()) :: term()
  def calculate_weighted_contradictions(_count, severities) when is_list(severities) do
    severities
    |> Enum.map(&severity_weight/1)
    |> Enum.sum()
  end

  defp severity_weight(:low), do: 0.5
  defp severity_weight(:medium), do: 1.0
  defp severity_weight(:high), do: 2.0
  defp severity_weight(:critical), do: 4.0
  defp severity_weight(_), do: 1.0

  @doc """
  Generates trust trajectory over time for visualization.

  ## Returns

  List of {day, trust_score} tuples for plotting.

  ## Example

      iex> trajectory = DecayModel.trust_trajectory(
      ...>   initial_trust: 1.0,
      ...>   days: 30,
      ...>   contradictions_per_week: 1.0
      ...> )
      iex> length(trajectory)
      31
      iex> {day, trust} = List.last(trajectory)
      iex> day
      30
  """
  @spec trust_trajectory(keyword()) :: [{integer(), float()}]
  def trust_trajectory(opts \\ []) do
    initial_trust = Keyword.get(opts, :initial_trust, 1.0)
    days = Keyword.get(opts, :days, 30)
    contradictions_per_week = Keyword.get(opts, :contradictions_per_week, 0.5)
    decay_rate = Keyword.get(opts, :decay_rate, @default_decay_rate)
    threshold = Keyword.get(opts, :threshold, @default_contradiction_threshold)

    0..days
    |> Enum.map(fn day ->
      total_contradictions = round(contradictions_per_week * day / 7.0)

      trust =
        calculate_trust(
          initial_trust: initial_trust,
          elapsed_days: day,
          contradictions: total_contradictions,
          decay_rate: decay_rate,
          threshold: threshold
        )

      {day, trust}
    end)
  end

  @doc """
  Provides human-readable explanation of trust score.

  ## Example

      iex> DecayModel.explain_trust(0.85, 7, 2)
      "Po 7 dnech s 2 rozpormi: důvěra 85% (vysoká). Mírný časový pokles, málo rozporů."
  """
  @spec explain_trust(trust :: float(), days :: integer(), contradictions :: integer()) ::
          String.t()
  @spec explain_trust(term(), term(), term()) :: term()
  def explain_trust(trust, days, contradictions) do
    level = trust_level(trust)
    percentage = round(trust * 100)

    level_text =
      case level do
        :high -> "vysoká"
        :medium -> "střední"
        :low -> "nízká"
        :critical -> "kritická"
      end

    decay_text =
      cond do
        days <= 1 -> "bez časového vlivu"
        days <= 7 -> "mírný časový pokles"
        days <= 30 -> "střednědobý časový pokles"
        true -> "dlouhodobý časový pokles"
      end

    contradiction_text =
      cond do
        contradictions == 0 -> "žádné rozpory"
        contradictions <= 2 -> "málo rozporů"
        contradictions <= 5 -> "několik rozporů"
        contradictions <= 10 -> "významné rozpory"
        true -> "závažné množství rozporů"
      end

    "Po #{days} dnech s #{contradictions} rozpormi: důvěra #{percentage}% (#{level_text}). #{String.capitalize(decay_text)}, #{contradiction_text}."
  end
end
