defmodule Prismatic.Config.FeatureFlags do
  @moduledoc """
  Feature flag system for Intelligence Fusion Network deployment.

  Provides controlled rollout of Intelligence Fusion Network capabilities
  with safety controls and performance monitoring integration.

  ## Environment Variables

  - `INTELLIGENCE_FUSION_ROLLOUT` - Rollout percentage ("0", "10", "25", "50", "75", "100")
  - `INTELLIGENCE_FUSION_FORCE_ENABLE` - Force enable for specific run IDs (comma-separated)
  - `INTELLIGENCE_FUSION_EMERGENCY_DISABLE` - Emergency disable override ("true"/"false")

  ## Usage

      # Check if Intelligence Fusion is enabled
      iex> FeatureFlags.intelligence_fusion_enabled?("run-123")
      true

      # Check rollout percentage
      iex> FeatureFlags.intelligence_fusion_rollout()
      25

      # Emergency disable
      iex> System.put_env("INTELLIGENCE_FUSION_EMERGENCY_DISABLE", "true")

  """

  require Logger

  @doc """
  Check if Intelligence Fusion Network is enabled for a specific run.

  Uses probabilistic rollout based on environment configuration.
  Supports force enable/disable for specific run IDs.

  ## Examples

      iex> FeatureFlags.intelligence_fusion_enabled?("run-123")
      true

      iex> FeatureFlags.intelligence_fusion_enabled?()
      false  # when rollout is 0%

  """
  @spec intelligence_fusion_enabled?(String.t() | nil) :: boolean()
  def intelligence_fusion_enabled?(run_id \\ nil) do
    cond do
      emergency_disabled?() ->
        false

      force_enabled?(run_id) ->
        true

      true ->
        rollout_percentage = intelligence_fusion_rollout()
        :rand.uniform(100) <= rollout_percentage
    end
  end

  @doc """
  Get current Intelligence Fusion Network rollout percentage.

  ## Examples

      iex> FeatureFlags.intelligence_fusion_rollout()
      25

  """
  @spec intelligence_fusion_rollout() :: integer()
  def intelligence_fusion_rollout do
    case System.get_env("INTELLIGENCE_FUSION_ROLLOUT") do
      "100" -> 100
      "75" -> 75
      "50" -> 50
      "25" -> 25
      "10" -> 10
      "5" -> 5
      _ -> 0
    end
  end

  @doc """
  Set Intelligence Fusion Network rollout percentage.

  ## Examples

      iex> FeatureFlags.set_intelligence_fusion_rollout(25)
      :ok

  """
  @spec set_intelligence_fusion_rollout(integer()) :: :ok
  def set_intelligence_fusion_rollout(percentage) when percentage in 0..100 do
    System.put_env("INTELLIGENCE_FUSION_ROLLOUT", to_string(percentage))

    Logger.info("Intelligence Fusion Network rollout set to #{percentage}%")

    # Broadcast rollout change
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "intelligence_fusion:rollout",
      {:rollout_changed, percentage}
    )

    :ok
  end

  @doc """
  Emergency disable Intelligence Fusion Network.

  Immediately disables Intelligence Fusion for all operations.

  ## Examples

      iex> FeatureFlags.emergency_disable_intelligence_fusion("high latency detected")
      :ok

  """
  @spec emergency_disable_intelligence_fusion(String.t()) :: :ok
  def emergency_disable_intelligence_fusion(reason) do
    System.put_env("INTELLIGENCE_FUSION_EMERGENCY_DISABLE", "true")
    System.put_env("INTELLIGENCE_FUSION_ROLLOUT", "0")

    Logger.error("Intelligence Fusion Network emergency disable: #{reason}")

    # Broadcast emergency disable
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "intelligence_fusion:emergency",
      {:emergency_disable, reason}
    )

    :ok
  end

  @doc """
  Re-enable Intelligence Fusion Network after emergency disable.

  ## Examples

      iex> FeatureFlags.re_enable_intelligence_fusion(10)
      :ok

  """
  @spec re_enable_intelligence_fusion(integer()) :: :ok
  def re_enable_intelligence_fusion(rollout_percentage \\ 10) do
    System.delete_env("INTELLIGENCE_FUSION_EMERGENCY_DISABLE")
    set_intelligence_fusion_rollout(rollout_percentage)

    Logger.info("Intelligence Fusion Network re-enabled at #{rollout_percentage}%")

    :ok
  end

  @doc """
  Get feature flag status summary for monitoring.

  ## Examples

      iex> FeatureFlags.status()
      %{
        intelligence_fusion: %{
          enabled: true,
          rollout: 25,
          emergency_disabled: false,
          force_enabled_runs: ["run-123"]
        }
      }

  """
  @spec status() :: map()
  def status do
    %{
      intelligence_fusion: %{
        enabled: intelligence_fusion_rollout() > 0 && !emergency_disabled?(),
        rollout: intelligence_fusion_rollout(),
        emergency_disabled: emergency_disabled?(),
        force_enabled_runs: get_force_enabled_runs()
      }
    }
  end

  # Private functions

  defp emergency_disabled? do
    System.get_env("INTELLIGENCE_FUSION_EMERGENCY_DISABLE") == "true"
  end

  defp force_enabled?(nil), do: false

  defp force_enabled?(run_id) do
    force_enabled_runs = get_force_enabled_runs()
    run_id in force_enabled_runs
  end

  defp get_force_enabled_runs do
    case System.get_env("INTELLIGENCE_FUSION_FORCE_ENABLE") do
      nil -> []
      "" -> []
      runs_str -> String.split(runs_str, ",")
    end
  end
end
