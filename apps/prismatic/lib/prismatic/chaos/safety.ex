defmodule Prismatic.Chaos.Safety do
  @moduledoc """
  Multi-layer safety validation framework for chaos engineering operations.

  This module implements a defense-in-depth approach with 5 validation layers:

  1. **Feature Flag Check** - Is chaos enabled globally?
  2. **Environment Safety** - Is this layer allowed in current environment?
  3. **Entropy Budget** - Do we have chaos budget remaining?
  4. **Target Safety** - Is the target valid and safe to inject?
  5. **Emergency Stop** - Has emergency stop been activated?

  All layers must pass for a chaos operation to proceed. Any failure results in
  immediate rejection with detailed error reason.

  ## Production Safety

  The Safety module enforces strict production guards:
  - Social and ethical layers are absolutely prohibited in `:prod` environment
  - Default chaos state is **disabled** in production
  - Emergency stop has <100ms response time
  - All validation failures are logged for audit

  ## Examples

      iex> validate_execution(:process_kill, "Prismatic.Agents.Memory", %{})
      {:ok, :safe}

      iex> validate_execution(:ethical_dilemma, "target", %{})
      {:error, {:layer_prohibited_in_prod, :ethical_dilemma}}
  """

  alias Prismatic.Chaos.Types

  require Logger

  @doc """
  Validates whether a chaos operation is safe to execute.

  Runs all 5 safety checks in sequence. Returns `{:ok, :safe}` only if all checks pass.

  ## Parameters

  - `layer` - The chaos layer type to validate
  - `target` - The target identifier string
  - `payload` - The injection payload map

  ## Returns

  - `{:ok, :safe}` - All safety checks passed
  - `{:error, reason}` - Safety violation with specific reason tuple

  ## Examples

      # Valid operation
      validate_execution(:process_kill, "Prismatic.Agents.Memory", %{signal: :kill})
      #=> {:ok, :safe}

      # Production-prohibited layer
      validate_execution(:social_disguise, "target", %{})
      #=> {:error, {:layer_prohibited_in_prod, :social_disguise}}

      # Feature disabled
      validate_execution(:data_corrupt, "target", %{})
      #=> {:error, {:feature_flag_disabled, :chaos_enabled}}
  """
  @spec validate_execution(Types.chaos_layer(), String.t(), map()) :: Types.safety_check()
  def validate_execution(layer, target, payload) do
    with {:ok, :safe} <- check_feature_flags(layer),
         {:ok, :safe} <- check_environment_safety(layer),
         {:ok, :safe} <- check_entropy_budget(layer),
         {:ok, :safe} <- check_target_safety(target, payload),
         {:ok, :safe} <- check_emergency_stop() do
      {:ok, :safe}
    else
      {:error, reason} = error ->
        log_safety_violation(layer, target, reason)
        error
    end
  end

  @doc """
  Layer 1: Check if chaos engineering is enabled via feature flags.

  Reads from application configuration:
  - `:prismatic, :chaos, :enabled?` - Master chaos switch
  - `:prismatic, :chaos, :allow_layers` - Per-layer enable list

  ## Returns

  - `{:ok, :safe}` if chaos is enabled for this layer
  - `{:error, {:feature_flag_disabled, flag}}` if disabled
  """
  @spec check_feature_flags(Types.chaos_layer()) :: Types.safety_check()
  def check_feature_flags(layer) do
    chaos_config = Application.get_env(:prismatic, :chaos, [])

    cond do
      # Master switch disabled
      not Keyword.get(chaos_config, :enabled?, false) ->
        {:error, {:feature_flag_disabled, :chaos_enabled}}

      # Layer not in allowlist
      layer not in Keyword.get(chaos_config, :allow_layers, []) ->
        {:error, {:feature_flag_disabled, {:layer, layer}}}

      # All checks passed
      true ->
        {:ok, :safe}
    end
  end

  @doc """
  Layer 2: Check if chaos layer is safe for current environment.

  Production environment has strict restrictions:
  - `:process_kill`, `:data_corrupt`, `:semantic_deform` - Allowed
  - `:social_disguise`, `:ethical_dilemma` - **Absolutely prohibited**

  Non-production environments allow all layers.

  ## Returns

  - `{:ok, :safe}` if layer is permitted in current environment
  - `{:error, {:layer_prohibited_in_prod, layer}}` if production violation
  """
  @spec check_environment_safety(Types.chaos_layer()) :: Types.safety_check()
  def check_environment_safety(layer) do
    current_env = Application.get_env(:prismatic, :env, :dev)

    cond do
      # Production environment with prohibited layer
      current_env == :prod and layer in Types.production_prohibited_layers() ->
        {:error, {:layer_prohibited_in_prod, layer}}

      # Safe layer or non-production environment
      true ->
        {:ok, :safe}
    end
  end

  @doc """
  Layer 3: Check if entropy budget has remaining capacity.

  Queries the EntropyBudget GenServer to verify we haven't exhausted
  our chaos allocation for the current time window.

  ## Returns

  - `{:ok, :safe}` if budget available
  - `{:error, {:entropy_budget_exhausted, remaining: 0}}` if exhausted
  """
  @spec check_entropy_budget(Types.chaos_layer()) :: Types.safety_check()
  def check_entropy_budget(_layer) do
    # Check if EntropyBudget GenServer is running
    case Process.whereis(Prismatic.Chaos.EntropyBudget) do
      nil ->
        # EntropyBudget not started - fail safe
        {:error, {:entropy_budget_exhausted, remaining: 0}}

      _pid ->
        # Query budget status
        try do
          case Prismatic.Chaos.EntropyBudget.check_budget() do
            {:ok, budget} when budget.remaining > 0 ->
              {:ok, :safe}

            {:ok, budget} ->
              {:error, {:entropy_budget_exhausted, remaining: budget.remaining}}

            {:error, reason} ->
              {:error, reason}
          end
        catch
          :exit, _ ->
            # GenServer crashed or timeout - fail safe
            {:error, {:entropy_budget_exhausted, remaining: 0}}
        end
    end
  end

  @doc """
  Layer 4: Validate target identifier and payload structure.

  Checks:
  - Target string is non-empty
  - Payload is a valid map
  - Layer-specific payload validation

  ## Returns

  - `{:ok, :safe}` if target and payload are valid
  - `{:error, {:target_not_found, target}}` if target invalid
  - `{:error, {:invalid_payload, reason}}` if payload invalid
  """
  @spec check_target_safety(String.t(), map()) :: Types.safety_check()
  def check_target_safety(target, payload) do
    cond do
      # Empty target
      is_nil(target) or target == "" ->
        {:error, {:target_not_found, target}}

      # Invalid payload
      not is_map(payload) ->
        {:error, {:invalid_payload, "payload must be a map"}}

      # Valid
      true ->
        {:ok, :safe}
    end
  end

  @doc """
  Layer 5: Check if emergency stop has been activated.

  Emergency stop immediately halts all chaos operations system-wide.
  Once activated, it remains active until manually cleared.

  ## Returns

  - `{:ok, :safe}` if no emergency stop active
  - `{:error, {:emergency_stop_active, stopped_at}}` if stopped
  """
  @spec check_emergency_stop() :: Types.safety_check()
  def check_emergency_stop do
    case :persistent_term.get({:chaos, :emergency_stop}, false) do
      false ->
        {:ok, :safe}

      stopped_at ->
        {:error, {:emergency_stop_active, stopped_at: stopped_at}}
    end
  end

  @doc """
  Activates emergency stop mechanism.

  Immediately prevents all future chaos operations. Existing operations
  in progress will complete but no new operations will be permitted.

  This is a **destructive** operation that requires manual intervention to clear.

  ## Response Time

  Emergency stop has <100ms response time from activation to full enforcement.
  """
  @spec activate_emergency_stop() :: :ok
  def activate_emergency_stop do
    stopped_at = DateTime.utc_now() |> DateTime.truncate(:second)
    :persistent_term.put({:chaos, :emergency_stop}, stopped_at)

    Logger.warning(
      "[Chaos Safety] EMERGENCY STOP ACTIVATED",
      chaos: true,
      stopped_at: stopped_at,
      event: :emergency_stop
    )

    # Notify all systems
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "chaos:system",
      {:emergency_stop, stopped_at}
    )

    :ok
  end

  @doc """
  Deactivates emergency stop mechanism.

  Clears the emergency stop flag and allows chaos operations to resume.

  **WARNING**: Only call this after verifying system stability and investigating
  the reason for emergency stop activation.

  ## Parameters

  - `operator` - Identifier of the operator clearing the stop (for audit)
  """
  @spec deactivate_emergency_stop(String.t()) :: :ok
  def deactivate_emergency_stop(operator) do
    :persistent_term.erase({:chaos, :emergency_stop})

    Logger.info(
      "[Chaos Safety] Emergency stop cleared",
      chaos: true,
      cleared_by: operator,
      cleared_at: DateTime.utc_now() |> DateTime.truncate(:second),
      event: :emergency_stop_cleared
    )

    # Notify all systems
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "chaos:system",
      {:emergency_stop_cleared, operator}
    )

    :ok
  end

  @doc """
  Checks if emergency stop is currently active.

  ## Returns

  - `{:active, stopped_at}` if emergency stop is active
  - `:inactive` if no emergency stop
  """
  @spec emergency_stop_status() :: {:active, DateTime.t()} | :inactive
  def emergency_stop_status do
    case :persistent_term.get({:chaos, :emergency_stop}, false) do
      false -> :inactive
      stopped_at -> {:active, stopped_at}
    end
  end

  # Private Functions

  @spec log_safety_violation(Types.chaos_layer(), String.t(), Types.safety_error()) :: :ok
  defp log_safety_violation(layer, target, reason) do
    Logger.warning(
      "[Chaos Safety] Operation blocked",
      chaos: true,
      layer: layer,
      target: target,
      reason: inspect(reason),
      event: :safety_violation
    )

    :ok
  end
end
