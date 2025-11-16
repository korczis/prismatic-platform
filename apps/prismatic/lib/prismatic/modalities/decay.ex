defmodule Prismatic.Modalities.Decay do
  @moduledoc """
  Decay functions for modality state evolution over time.

  Implements multiple decay strategies matching neuroscience-based temporal dynamics:

  - **Exponential Decay**: Most common in neuroscience (neurotransmitter clearance, memory consolidation)
    - Formula: `value(t) = initial * exp(-t / tau)` where tau = half_life / ln(2)
    - Used for: Short-term memory, arousal, emotional states
    - Example: Working memory decay (half-life ~15-30s), cortisol clearance

  - **Linear Decay**: Constant rate of decline (simple, predictable)
    - Formula: `value(t) = initial - (rate * t)` with floor at 0.0
    - Used for: Resource depletion, fatigue accumulation
    - Example: Cognitive fatigue during sustained attention

  - **Step Decay**: Discrete drops at intervals (plateaus then sudden decline)
    - Formula: `value(t) = initial * step_factor^floor(t / interval)`
    - Used for: Periodic processes, circadian rhythms
    - Example: Energy levels across sleep-wake cycles

  - **Logistic Decay**: S-curved decline (slow → fast → slow)
    - Formula: `value(t) = L / (1 + exp(k * (t - t0)))` where L = carrying capacity
    - Used for: Habituation, satiation, learning curves (inverted)
    - Example: Novelty response habituation

  ## Usage

      # Exponential decay (neurotransmitter-like)
      Decay.apply(:exponential, 1.0, 900, %{half_life: 600})
      # => 0.629 (after 900s with 600s half-life)

      # Linear decay (fatigue-like)
      Decay.apply(:linear, 1.0, 1800, %{rate: 0.0001})
      # => 0.82 (after 30 min at 0.0001/s rate)

      # Step decay (circadian-like)
      Decay.apply(:step, 1.0, 7200, %{interval: 3600, step_factor: 0.9})
      # => 0.81 (2 steps at 1-hour intervals, 10% drop each)

      # Logistic decay (habituation-like)
      Decay.apply(:logistic, 1.0, 300, %{midpoint: 600, steepness: 0.01})
      # => 0.95 (slow initial decay, accelerates near midpoint)

  ## Neuroscience Foundations

  **Exponential Decay (Gold Standard)**:
  - **Neurotransmitter Clearance**: Synaptic ACh, DA, 5-HT follow exponential decay
  - **Memory Consolidation**: Ebbinghaus forgetting curve (1885) - exponential
  - **Hebbian Plasticity**: LTP/LTD decay exponentially (hours to days)
  - **Half-Life Examples**:
    - Working memory: 15-30 seconds
    - Short-term memory: 15-30 minutes
    - Cortisol (stress): 60-90 minutes
    - Long-term memory: days to years (slow tau)

  **Linear Decay (Simpler Models)**:
  - **Cognitive Fatigue**: Vigilance decrement during sustained attention tasks
  - **Resource Depletion**: Glucose, ATP in neurons (approximate linearity)
  - **Simple Pharmacokinetics**: Zero-order elimination (constant rate)

  **Step Decay (Discrete Processes)**:
  - **Circadian Rhythms**: Sleep pressure accumulates, drops at sleep onset
  - **Ultradian Rhythms**: 90-minute cycles (BRAC - Basic Rest-Activity Cycle)
  - **Medication Dosing**: Discrete doses → step pattern

  **Logistic Decay (Complex Dynamics)**:
  - **Habituation**: Repeated stimulus → reduced response (sigmoidal decline)
  - **Satiation**: Hunger → eating → satiety (S-curve)
  - **Learning Curves (Inverted)**: Skill acquisition plateaus (logistic growth)

  ## Implementation Notes

  - All functions return `value >= 0.0` (no negative states)
  - All functions accept `elapsed_time` in seconds (consistent units)
  - Decay parameters validated for physical plausibility
  - Optimized for real-time state updates (microsecond performance)
  """

  @type decay_type :: :exponential | :linear | :step | :logistic
  @type decay_params :: %{
          optional(:half_life) => pos_integer(),
          optional(:rate) => float(),
          optional(:interval) => pos_integer(),
          optional(:step_factor) => float(),
          optional(:midpoint) => pos_integer(),
          optional(:steepness) => float()
        }

  @doc """
  Apply decay function to a value based on elapsed time.

  ## Parameters

  - `type`: Decay function type (`:exponential`, `:linear`, `:step`, `:logistic`)
  - `initial_value`: Starting value (typically 0.0 to 1.0 for normalized modalities)
  - `elapsed_seconds`: Time elapsed since initial state (in seconds)
  - `params`: Decay-specific parameters (see each function for required params)

  ## Returns

  Decayed value (always >= 0.0)

  ## Examples

      # Exponential decay
      iex> Decay.apply(:exponential, 1.0, 600, %{half_life: 600})
      0.5

      # Linear decay
      iex> Decay.apply(:linear, 1.0, 1000, %{rate: 0.0005})
      0.5

      # Step decay
      iex> Decay.apply(:step, 1.0, 3600, %{interval: 1800, step_factor: 0.8})
      0.64

      # Logistic decay
      iex> Decay.apply(:logistic, 1.0, 500, %{midpoint: 500, steepness: 0.01})
      0.5
  """
  @spec apply(decay_type(), float(), non_neg_integer(), decay_params()) :: float()
  def apply(type, initial_value, elapsed_seconds, params)

  @spec apply(term(), term(), term(), term()) :: term()
  def apply(:exponential, initial_value, elapsed_seconds, %{half_life: half_life}) do
    exponential(initial_value, elapsed_seconds, half_life)
  end

  @spec apply(term(), term(), term(), term()) :: term()
  def apply(:linear, initial_value, elapsed_seconds, %{rate: rate}) do
    linear(initial_value, elapsed_seconds, rate)
  end

  @spec apply(term(), term(), term(), term(), term()) :: term()
  def apply(:step, initial_value, elapsed_seconds, %{interval: interval, step_factor: step_factor}) do
    step(initial_value, elapsed_seconds, interval, step_factor)
  end

  @spec apply(term(), term(), term(), term(), term()) :: term()
  def apply(:logistic, initial_value, elapsed_seconds, %{midpoint: midpoint, steepness: steepness}) do
    logistic(initial_value, elapsed_seconds, midpoint, steepness)
  end

  @doc """
  Exponential decay: `value(t) = initial * exp(-t / tau)`.

  Most common in neuroscience - models neurotransmitter clearance, memory decay.

  ## Parameters

  - `initial_value`: Starting value
  - `elapsed_seconds`: Time elapsed (seconds)
  - `half_life`: Time for value to reach 50% (seconds)

  ## Formula

      tau = half_life / ln(2)  # Time constant
      value(t) = initial * exp(-t / tau)

  ## Examples

      # Short-term memory (15s half-life)
      iex> Decay.exponential(1.0, 15, 15)
      0.5

      # Long-term memory (1 hour half-life)
      iex> Decay.exponential(1.0, 3600, 3600)
      0.5
  """
  @spec exponential(float(), non_neg_integer(), pos_integer()) :: float()
  def exponential(initial_value, elapsed_seconds, half_life) when half_life > 0 do
    # tau = half_life / ln(2) ≈ half_life / 0.693147
    tau = half_life / :math.log(2)
    initial_value * :math.exp(-elapsed_seconds / tau)
  end

  @doc """
  Linear decay: `value(t) = initial - (rate * t)`.

  Constant rate of decline, simpler than exponential.

  ## Parameters

  - `initial_value`: Starting value
  - `elapsed_seconds`: Time elapsed (seconds)
  - `rate`: Decay rate (value units per second)

  ## Formula

      value(t) = max(0, initial - rate * t)

  ## Examples

      # Cognitive fatigue (0.0001/s rate = 0.36/hour)
      iex> Decay.linear(1.0, 3600, 0.0001)
      0.64

      # Rapid depletion (0.001/s rate = 3.6/hour)
      iex> Decay.linear(1.0, 500, 0.001)
      0.5
  """
  @spec linear(float(), non_neg_integer(), float()) :: float()
  def linear(initial_value, elapsed_seconds, rate) when rate >= 0 do
    max(0.0, initial_value - rate * elapsed_seconds)
  end

  @doc """
  Step decay: `value(t) = initial * step_factor^floor(t / interval)`.

  Discrete drops at regular intervals - plateaus then sudden decline.

  ## Parameters

  - `initial_value`: Starting value
  - `elapsed_seconds`: Time elapsed (seconds)
  - `interval`: Time between steps (seconds)
  - `step_factor`: Multiplicative factor per step (e.g., 0.9 = 10% drop)

  ## Formula

      steps = floor(t / interval)
      value(t) = initial * step_factor^steps

  ## Examples

      # Energy drops every hour by 10%
      iex> Decay.step(1.0, 7200, 3600, 0.9)
      0.81  # 2 hours = 2 steps = 0.9^2

      # Medication dosing every 4 hours, 20% drop
      iex> Decay.step(1.0, 14400, 14400, 0.8)
      0.8  # 1 step at 4 hours
  """
  @spec step(float(), non_neg_integer(), pos_integer(), float()) :: float()
  def step(initial_value, elapsed_seconds, interval, step_factor)
      when interval > 0 and step_factor >= 0 and step_factor <= 1 do
    steps = div(elapsed_seconds, interval)
    initial_value * :math.pow(step_factor, steps)
  end

  @doc """
  Logistic decay: `value(t) = L / (1 + exp(k * (t - t0)))`.

  S-curved decline - slow initial decay, rapid middle, slow final.

  ## Parameters

  - `initial_value`: Starting value (carrying capacity L)
  - `elapsed_seconds`: Time elapsed (seconds)
  - `midpoint`: Time at 50% decay (inflection point t0)
  - `steepness`: Steepness of S-curve (k, typically 0.001-0.1)

  ## Formula

      value(t) = L / (1 + exp(k * (t - t0)))

  ## Examples

      # Habituation with midpoint at 10 min
      iex> Decay.logistic(1.0, 600, 600, 0.01)
      0.5  # At midpoint

      # Slow initial habituation
      iex> Decay.logistic(1.0, 100, 600, 0.01)
      0.993  # Still near initial value
  """
  @spec logistic(float(), non_neg_integer(), pos_integer(), float()) :: float()
  def logistic(initial_value, elapsed_seconds, midpoint, steepness)
      when midpoint > 0 and steepness > 0 do
    initial_value / (1 + :math.exp(steepness * (elapsed_seconds - midpoint)))
  end

  @doc """
  Calculate time to reach target value given decay parameters.

  Inverse of decay functions - useful for scheduling, predictions.

  ## Examples

      # Time to reach 0.5 with exponential decay (half-life)
      iex> Decay.time_to_value(:exponential, 1.0, 0.5, %{half_life: 600})
      600

      # Time to reach 0.25 with linear decay
      iex> Decay.time_to_value(:linear, 1.0, 0.25, %{rate: 0.001})
      750
  """
  @spec time_to_value(decay_type(), float(), float(), decay_params()) ::
          non_neg_integer() | :never
  def time_to_value(:exponential, initial_value, target_value, %{half_life: half_life})
      when target_value > 0 and target_value < initial_value do
    # t = -tau * ln(target / initial)
    tau = half_life / :math.log(2)
    round(-tau * :math.log(target_value / initial_value))
  end

  def time_to_value(:linear, initial_value, target_value, %{rate: rate})
      when target_value >= 0 and target_value < initial_value and rate > 0 do
    # t = (initial - target) / rate
    round((initial_value - target_value) / rate)
  end

  def time_to_value(:step, initial_value, target_value, %{
        interval: interval,
        step_factor: step_factor
      })
      when target_value > 0 and target_value < initial_value and step_factor > 0 and
             step_factor < 1 do
    # steps = log(target / initial) / log(step_factor)
    steps = :math.log(target_value / initial_value) / :math.log(step_factor)
    round(steps * interval)
  end

  def time_to_value(:logistic, initial_value, target_value, %{
        midpoint: midpoint,
        steepness: steepness
      })
      when target_value > 0 and target_value < initial_value do
    # t = t0 + (1/k) * ln((L/target) - 1)
    round(midpoint + 1 / steepness * :math.log(initial_value / target_value - 1))
  end

  def time_to_value(_, _, _, _), do: :never
end
