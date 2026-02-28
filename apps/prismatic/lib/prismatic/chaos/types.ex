defmodule Prismatic.Chaos.Types do
  @moduledoc """
  Core type definitions for the Epistemic Chaos Monkey (ECM) system.

  This module defines all foundational types used throughout the chaos engineering
  infrastructure, ensuring type safety and clear contracts across the system.

  ## Type Categories

  - **Events**: ChaosEvent structure for tracking chaos operations
  - **Layers**: Five fault injection layer types
  - **Metrics**: ResilienceScore, MTTR, impact measurements
  - **Budget**: EntropyBudget for rate limiting chaos
  - **Status**: Operational states and outcomes

  ## Safety

  All chaos events include the `chaos: true` flag to enable filtering and tracing.
  Production environments have strict layer restrictions enforced at compile time.
  """

  @typedoc """
  A chaos event represents a single fault injection operation with full lifecycle tracking.

  ## Fields

  - `id` - Unique identifier (UUID v7 for temporal ordering)
  - `type` - Which of the 5 chaos layers this event belongs to
  - `target` - String identifier of the target (process name, Blackboard key, agent ID)
  - `payload` - Layer-specific injection parameters
  - `inserted_at` - When the chaos was injected (UTC)
  - `detected_at` - When the system detected the fault (nil if undetected)
  - `resolved_at` - When the system recovered (nil if unresolved)
  - `outcome` - Final result of the chaos injection
  - `resilience_score` - Computed 0.0-1.0 score (nil until resolved)
  - `metadata` - Additional context (environment, intensity, operator)

  ## Example

      %ChaosEvent{
        id: "01HQZX...",
        type: :process_kill,
        target: "Prismatic.Agents.Memory",
        payload: %{child_id: "memory_123", signal: :brutal_kill},
        inserted_at: ~U[2025-10-09 13:47:00Z],
        detected_at: ~U[2025-10-09 13:47:00.245Z],
        resolved_at: ~U[2025-10-09 13:47:02.103Z],
        outcome: :success,
        resilience_score: 0.87,
        metadata: %{env: :dev, intensity: :medium, operator: "system"}
      }
  """
  @type chaos_event :: %{
          id: String.t(),
          type: chaos_layer(),
          target: String.t(),
          payload: map(),
          inserted_at: DateTime.t(),
          detected_at: DateTime.t() | nil,
          resolved_at: DateTime.t() | nil,
          outcome: chaos_outcome(),
          resilience_score: resilience_score() | nil,
          metadata: map()
        }

  @typedoc """
  The five fault injection layers of the Epistemic Chaos Monkey.

  ## Layers

  - `:process_kill` - Supervised child process termination (OTP level)
  - `:data_corrupt` - Blackboard state mutations (data level)
  - `:semantic_deform` - Timestamp/locale/unit perturbations (semantic level)
  - `:social_disguise` - Flagged authoritative messages (social level)
  - `:ethical_dilemma` - Controlled prompt injections (ethical level, dev/test only)

  ## Production Safety

  Only `:process_kill`, `:data_corrupt`, and `:semantic_deform` are permitted in
  production environments. Social and ethical layers are strictly forbidden and
  enforced by safety validation.
  """
  @type chaos_layer ::
          :process_kill | :data_corrupt | :semantic_deform | :social_disguise | :ethical_dilemma

  @typedoc """
  Outcome of a chaos injection operation.

  - `:success` - Fault injected and system behavior observed
  - `:failure` - Injection failed or was prevented by safety checks
  - `:timeout` - System did not detect/resolve within timeout window
  - `:emergency_stop` - Terminated by emergency stop mechanism
  """
  @type chaos_outcome :: :success | :failure | :timeout | :emergency_stop

  @typedoc """
  Resilience score computed from detection, recovery, and impact metrics.

  Score ranges from 0.0 (complete failure) to 1.0 (perfect resilience).

  ## Components

  - Detection score (40%): How quickly the fault was detected
  - Recovery score (40%): How quickly the system recovered
  - Impact score (20%): Scope of disruption (isolated vs cascading)

  ## Score Ranges

  - `0.9-1.0`: Excellent - Sub-second detection, minimal impact
  - `0.7-0.9`: Good - Fast detection, contained impact
  - `0.5-0.7`: Fair - Moderate latency, some propagation
  - `0.3-0.5`: Poor - Slow detection, significant impact
  - `0.0-0.3`: Critical - Undetected or cascading failure
  """
  @type resilience_score :: float()

  @typedoc """
  Entropy budget controls the rate and intensity of chaos injections.

  ## Fields

  - `total` - Maximum chaos events allowed in the time window
  - `remaining` - Events remaining in current window
  - `window_start` - When the current time window started (UTC)
  - `window_duration_ms` - Duration of the time window (typically 3600000ms = 1 hour)
  - `intensity` - Current intensity level (:low, :medium, :high)

  ## Example

      %EntropyBudget{
        total: 100,
        remaining: 73,
        window_start: ~U[2025-10-09 13:00:00Z],
        window_duration_ms: 3_600_000,
        intensity: :medium
      }
  """
  @type entropy_budget :: %{
          total: non_neg_integer(),
          remaining: non_neg_integer(),
          window_start: DateTime.t(),
          window_duration_ms: pos_integer(),
          intensity: chaos_intensity()
        }

  @typedoc """
  Intensity levels for chaos injection.

  - `:low` - Minimal chaos, single layer, low frequency (good for initial testing)
  - `:medium` - Moderate chaos, multiple layers, moderate frequency (standard testing)
  - `:high` - Aggressive chaos, all layers, high frequency (stress testing)
  - `:custom` - User-defined intensity with custom parameters

  Intensity affects entropy budget allocation and injector behavior.
  """
  @type chaos_intensity :: :low | :medium | :high | :custom

  @typedoc """
  Mean Time To Detect (MTTD) in milliseconds.

  Measures how long it takes the system to detect a fault after injection.
  Lower is better.
  """
  @type mttd :: non_neg_integer()

  @typedoc """
  Mean Time To Recover (MTTR) in milliseconds.

  Measures how long it takes the system to recover from a detected fault.
  Lower is better.
  """
  @type mttr :: non_neg_integer()

  @typedoc """
  Impact scope of a chaos event.

  - `:isolated` - Fault contained to single component (score boost: +0.3)
  - `:localized` - Fault affected nearby components (neutral)
  - `:cascading` - Fault propagated across system boundaries (score penalty: -0.3)
  """
  @type impact_scope :: :isolated | :localized | :cascading

  @typedoc """
  Safety validation result.

  - `{:ok, :safe}` - All safety checks passed
  - `{:error, reason}` - Safety violation detected with reason
  """
  @type safety_check :: {:ok, :safe} | {:error, safety_error()}

  @typedoc """
  Safety error reasons for blocked chaos operations.
  """
  @type safety_error ::
          {:layer_prohibited_in_prod, chaos_layer()}
          | {:entropy_budget_exhausted, remaining: non_neg_integer()}
          | {:emergency_stop_active, stopped_at: DateTime.t()}
          | {:feature_flag_disabled, flag: atom()}
          | {:target_not_found, target: String.t()}
          | {:invalid_payload, reason: String.t()}

  @typedoc """
  Chaos profile combining multiple configuration parameters.

  - `:dev` - Development profile (all layers, high budget)
  - `:test` - Testing profile (production-safe layers only)
  - `:staging` - Pre-production profile (conservative settings)
  - `:prod` - Production profile (strict safety, minimal layers)
  """
  @type chaos_profile :: :dev | :test | :staging | :prod

  @doc """
  Creates a new chaos event struct with default values.

  ## Examples

      iex> new_event(:process_kill, "Prismatic.Agents.Memory", %{signal: :kill})
      %{
        type: :process_kill,
        target: "Prismatic.Agents.Memory",
        payload: %{signal: :kill},
        inserted_at: ~U[...],
        ...
      }
  """
  @spec new_event(chaos_layer(), String.t(), map()) :: chaos_event()
  def new_event(type, target, payload) do
    %{
      id: generate_event_id(),
      type: type,
      target: target,
      payload: payload,
      inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      detected_at: nil,
      resolved_at: nil,
      outcome: nil,
      resilience_score: nil,
      metadata: %{
        chaos: true,
        env: Application.get_env(:prismatic, :env, :dev),
        operator: "system"
      }
    }
  end

  @doc """
  Generates a UUID v4 for chaos event identification.

  Uses Ecto's UUID generation for compatibility with existing infrastructure.
  """
  @spec generate_event_id() :: String.t()
  def generate_event_id do
    Ecto.UUID.generate()
  end

  @doc """
  Returns the list of layers allowed in production environments.
  """
  @spec production_safe_layers() :: [chaos_layer()]
  def production_safe_layers do
    [:process_kill, :data_corrupt, :semantic_deform]
  end

  @doc """
  Returns the list of layers prohibited in production environments.
  """
  @spec production_prohibited_layers() :: [chaos_layer()]
  def production_prohibited_layers do
    [:social_disguise, :ethical_dilemma]
  end

  @doc """
  Checks if a chaos layer is safe to use in the current environment.

  ## Examples

      iex> layer_safe_for_env?(:process_kill, :prod)
      true

      iex> layer_safe_for_env?(:ethical_dilemma, :prod)
      false

      iex> layer_safe_for_env?(:social_disguise, :dev)
      true
  """
  @spec layer_safe_for_env?(chaos_layer(), atom()) :: boolean()
  def layer_safe_for_env?(layer, :prod) do
    layer in production_safe_layers()
  end

  def layer_safe_for_env?(_layer, _env), do: true
end
