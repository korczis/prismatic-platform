defmodule Sparkline.Analysis.ViralityScorerConfig do
  @moduledoc """
  Configuration and version management for virality scoring.

  This module provides:
  - Version selection (v1 or v2)
  - Kill switch management
  - Format bias monitoring
  - Automatic deprecation triggers
  """

  require Logger

  @default_version :v1
  @available_versions [:v1, :v2]

  # Memory Safety: Whitelist for env var to atom conversion
  @version_whitelist %{"v1" => :v1, "v2" => :v2}

  # Monitoring thresholds from RFC
  # 15% systematic format preference triggers deprecation
  @format_bias_threshold 0.15
  # 40% variance for >50% of inputs triggers deprecation
  @variance_threshold 0.40

  @doc """
  Gets the current virality scorer version.

  Checks in order:
  1. Runtime kill switch (forces v1 if active)
  2. Application config
  3. Environment variable
  4. Default (v1)
  """
  @spec get_version() :: :v1 | :v2
  def get_version do
    cond do
      # Kill switch forces v1
      kill_switch_active?() ->
        Logger.warning("[ViralityScorerConfig] Kill switch active - forcing v1")
        :v1

      # Application config
      version = Application.get_env(:sparkline, :virality_scorer_version) ->
        validate_version(version)

      # Environment variable
      version = System.get_env("VIRALITY_SCORER_VERSION") ->
        # Memory Safety: Whitelist lookup instead of String.to_atom
        case Map.get(@version_whitelist, version) do
          nil ->
            Logger.warning(
              "[ViralityScorerConfig] Unknown version #{inspect(version)} from env, defaulting to #{@default_version}"
            )

            @default_version

          atom_version ->
            validate_version(atom_version)
        end

      # Default
      true ->
        @default_version
    end
  end

  @doc """
  Sets the virality scorer version at runtime.

  This is useful for testing and gradual rollout.
  """
  @spec set_version(:v1 | :v2) :: :ok
  def set_version(version) when version in @available_versions do
    Application.put_env(:sparkline, :virality_scorer_version, version)
    Logger.info("[ViralityScorerConfig] Set virality scorer version to #{version}")
    :ok
  end

  def set_version(version) do
    Logger.error("[ViralityScorerConfig] Invalid version: #{inspect(version)}")
    {:error, "Invalid version. Must be one of: #{inspect(@available_versions)}"}
  end

  @doc """
  Activates the kill switch, forcing all scoring to use v1.

  This is the emergency deprecation mechanism from the RFC.
  """
  @spec activate_kill_switch(String.t()) :: :ok
  def activate_kill_switch(reason) do
    Application.put_env(:sparkline, :virality_scorer_kill_switch, true)
    Application.put_env(:sparkline, :virality_scorer_kill_switch_reason, reason)
    Application.put_env(:sparkline, :virality_scorer_kill_switch_timestamp, DateTime.utc_now())

    Logger.error("[ViralityScorerConfig] KILL SWITCH ACTIVATED: #{reason}")

    # Optionally notify monitoring system
    notify_monitoring(:kill_switch_activated, %{reason: reason})

    :ok
  end

  @doc """
  Deactivates the kill switch, allowing normal version selection.
  """
  @spec deactivate_kill_switch() :: :ok
  def deactivate_kill_switch do
    Application.delete_env(:sparkline, :virality_scorer_kill_switch)
    Application.delete_env(:sparkline, :virality_scorer_kill_switch_reason)
    Application.delete_env(:sparkline, :virality_scorer_kill_switch_timestamp)

    Logger.info("[ViralityScorerConfig] Kill switch deactivated")

    notify_monitoring(:kill_switch_deactivated, %{})

    :ok
  end

  @doc """
  Checks if the kill switch is currently active.
  """
  @spec kill_switch_active?() :: boolean()
  def kill_switch_active? do
    Application.get_env(:sparkline, :virality_scorer_kill_switch, false)
  end

  @doc """
  Gets kill switch status with details.
  """
  @spec kill_switch_status() :: map()
  def kill_switch_status do
    %{
      active: kill_switch_active?(),
      reason: Application.get_env(:sparkline, :virality_scorer_kill_switch_reason),
      timestamp: Application.get_env(:sparkline, :virality_scorer_kill_switch_timestamp)
    }
  end

  @doc """
  Records format bias observation for monitoring.

  If bias exceeds threshold, triggers automatic deprecation.
  """
  @spec record_format_bias(float(), String.t()) :: :ok | :deprecated
  def record_format_bias(bias_coefficient, context) do
    if abs(bias_coefficient) > @format_bias_threshold do
      Logger.error(
        "[ViralityScorerConfig] Format bias exceeded threshold: #{bias_coefficient} in #{context}"
      )

      activate_kill_switch(
        "Format bias detected: #{bias_coefficient} (threshold: #{@format_bias_threshold})"
      )

      :deprecated
    else
      Logger.debug("[ViralityScorerConfig] Format bias within tolerance: #{bias_coefficient}")
      :ok
    end
  end

  @doc """
  Records variance observation for monitoring.

  If variance exceeds threshold, triggers automatic deprecation.
  """
  @spec record_variance(float(), String.t()) :: :ok | :deprecated
  def record_variance(variance, context) do
    if variance > @variance_threshold do
      Logger.error(
        "[ViralityScorerConfig] Variance exceeded threshold: #{variance} in #{context}"
      )

      activate_kill_switch("Variance exceeded: #{variance} (threshold: #{@variance_threshold})")
      :deprecated
    else
      Logger.debug("[ViralityScorerConfig] Variance within tolerance: #{variance}")
      :ok
    end
  end

  @doc """
  Performs side-by-side scoring with both versions for comparison.

  Useful for shadow mode operation and monitoring.
  """
  @spec dual_score(map() | list() | nil) :: map()
  def dual_score(modality_expressions) do
    v1_result = Sparkline.Analysis.ViralityScorer.score(modality_expressions)
    v2_result = Sparkline.Analysis.ViralityScorerV2.score(modality_expressions)

    difference = abs(v1_result.viral_potential - v2_result.viral_potential)

    %{
      v1: v1_result,
      v2: v2_result,
      difference: Float.round(difference, 3),
      percentage_change: Float.round(difference / max(v1_result.viral_potential, 0.001) * 100, 1)
    }
  end

  @doc """
  Gets configuration summary for debugging and monitoring.
  """
  @spec get_config() :: map()
  def get_config do
    %{
      current_version: get_version(),
      available_versions: @available_versions,
      kill_switch: kill_switch_status(),
      thresholds: %{
        format_bias: @format_bias_threshold,
        variance: @variance_threshold
      },
      environment: %{
        config_version: Application.get_env(:sparkline, :virality_scorer_version),
        env_version: System.get_env("VIRALITY_SCORER_VERSION")
      }
    }
  end

  # Private helpers

  defp validate_version(version) when version in @available_versions, do: version

  defp validate_version(version) do
    Logger.warning(
      "[ViralityScorerConfig] Invalid version #{inspect(version)}, falling back to #{@default_version}"
    )

    @default_version
  end

  defp notify_monitoring(event, data) do
    # This would integrate with your monitoring system
    # For now, just log it
    Logger.info("[ViralityScorerConfig] Monitoring event: #{event}, data: #{inspect(data)}")
  end
end
