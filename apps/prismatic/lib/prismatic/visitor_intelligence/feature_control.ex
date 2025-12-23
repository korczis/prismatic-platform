defmodule Prismatic.VisitorIntelligence.FeatureControl do
  @moduledoc """
  Feature flag control for HAWKEYE visitor intelligence system.

  Provides granular production kill switches for safe rollout of visitor intelligence
  features. Wraps the core FeatureFlags system with VI-specific helpers.

  ## Feature Flags

  ### Global Control
  - `:vi_enabled` - Master kill switch for entire visitor intelligence (default: false)

  ### Stage-Level Control
  - `:vi_ingest_enabled` - Controls event ingestion (default: false)
  - `:vi_enrichment_enabled` - Controls enrichment stage (default: false)
  - `:vi_inference_enabled` - Controls inference stage (default: false)

  ### Protection Control
  - `:vi_rate_limiting_enabled` - Controls rate limiting protection (default: false)
  - `:vi_telemetry_enabled` - Controls telemetry emission and logging (default: false)

  ## Safe Defaults

  All flags default to DISABLED (false) for production safety:
  - New deployments have VI completely disabled
  - Must explicitly enable for rollout
  - Fail-closed behavior on unknown flags

  ## Per-Workspace Override

  All flags support workspace-specific overrides using the existing FeatureFlags
  system with workspace_id as the user context:

      # Enable for specific workspace
      FeatureFlags.enable(:vi_enabled, users: ["workspace_123"])

      # Enable with percentage rollout
      FeatureFlags.enable(:vi_enabled, percentage: 10)

  ## Rollout Strategy

  1. Deploy code with all flags disabled (safe default)
  2. Enable :vi_enabled for pilot workspaces
  3. Enable :vi_ingest_enabled for pilot workspaces
  4. Gradually enable enrichment and inference stages
  5. Monitor metrics and error rates
  6. Scale percentage rollout (1% → 5% → 25% → 100%)

  ## Usage

      # Check if entire VI system enabled for workspace
      if FeatureControl.enabled?("workspace_123") do
        # Process visitor intelligence
      end

      # Check specific stage
      if FeatureControl.ingest_enabled?("workspace_123") do
        # Allow event ingestion
      end

  ## Performance

  - Query latency: <1ms (ETS-backed)
  - No database calls
  - Thread-safe concurrent access
  - Deterministic workspace assignment

  ## Error Handling

  - Unknown flags return false (fail-closed)
  - Invalid workspace_id returns false
  - Missing ETS table returns false (graceful degradation)
  """

  alias Prismatic.FeatureFlags

  require Logger

  # Feature flag key definitions - centralized to prevent magic atoms
  @vi_enabled_flag :vi_enabled
  @vi_ingest_enabled_flag :vi_ingest_enabled
  @vi_enrichment_enabled_flag :vi_enrichment_enabled
  @vi_inference_enabled_flag :vi_inference_enabled
  @vi_rate_limiting_enabled_flag :vi_rate_limiting_enabled
  @vi_telemetry_enabled_flag :vi_telemetry_enabled

  @type workspace_id :: String.t()

  @doc """
  Check if visitor intelligence is enabled for a workspace.

  Master kill switch - when disabled, all VI functionality should be blocked.

  ## Examples

      FeatureControl.enabled?("workspace_123")  # => true/false

  ## Returns

  - `true` - VI enabled for this workspace
  - `false` - VI disabled (default) or workspace not in rollout
  """
  @spec enabled?(workspace_id()) :: boolean()
  def enabled?(workspace_id) when is_binary(workspace_id) do
    check_flag(@vi_enabled_flag, workspace_id)
  end

  def enabled?(_), do: false

  @doc """
  Check if event ingestion is enabled for a workspace.

  Controls whether events are accepted into the Broadway pipeline.
  When disabled, ingest returns {:error, :disabled}.

  ## Examples

      FeatureControl.ingest_enabled?("workspace_123")  # => true/false

  ## Returns

  - `true` - Ingest enabled for this workspace
  - `false` - Ingest disabled (default) or workspace not in rollout
  """
  @spec ingest_enabled?(workspace_id()) :: boolean()
  def ingest_enabled?(workspace_id) when is_binary(workspace_id) do
    # Must have both master flag AND ingest flag enabled
    enabled?(workspace_id) and check_flag(@vi_ingest_enabled_flag, workspace_id)
  end

  def ingest_enabled?(_), do: false

  @doc """
  Check if enrichment stage is enabled for a workspace.

  Controls whether Broadway enrichment stage processes events or passes them through.
  When disabled, enrichment stage is a no-op (events pass through unchanged).

  ## Examples

      FeatureControl.enrichment_enabled?("workspace_123")  # => true/false

  ## Returns

  - `true` - Enrichment enabled for this workspace
  - `false` - Enrichment disabled (default) or workspace not in rollout
  """
  @spec enrichment_enabled?(workspace_id()) :: boolean()
  def enrichment_enabled?(workspace_id) when is_binary(workspace_id) do
    # Must have both master flag AND enrichment flag enabled
    enabled?(workspace_id) and check_flag(@vi_enrichment_enabled_flag, workspace_id)
  end

  def enrichment_enabled?(_), do: false

  @doc """
  Check if inference stage is enabled for a workspace.

  Controls whether Broadway inference stage processes events or passes them through.
  When disabled, inference stage is a no-op (events pass through unchanged).

  ## Examples

      FeatureControl.inference_enabled?("workspace_123")  # => true/false

  ## Returns

  - `true` - Inference enabled for this workspace
  - `false` - Inference disabled (default) or workspace not in rollout
  """
  @spec inference_enabled?(workspace_id()) :: boolean()
  def inference_enabled?(workspace_id) when is_binary(workspace_id) do
    # Must have both master flag AND inference flag enabled
    enabled?(workspace_id) and check_flag(@vi_inference_enabled_flag, workspace_id)
  end

  def inference_enabled?(_), do: false

  @doc """
  Check if rate limiting is enabled for a workspace.

  Controls whether rate limiting protection is applied to visitor intelligence
  beacon endpoints. When disabled, rate limiter operates in pass-through mode.

  ## Examples

      FeatureControl.rate_limiting_enabled?("workspace_123")  # => true/false

  ## Returns

  - `true` - Rate limiting enabled for this workspace
  - `false` - Rate limiting disabled (default) or workspace not in rollout
  """
  @spec rate_limiting_enabled?(workspace_id()) :: boolean()
  def rate_limiting_enabled?(workspace_id) when is_binary(workspace_id) do
    # Must have both master flag AND rate limiting flag enabled
    enabled?(workspace_id) and check_flag(@vi_rate_limiting_enabled_flag, workspace_id)
  end

  def rate_limiting_enabled?(_), do: false

  @doc """
  Check if telemetry emission is enabled for a workspace.

  Controls whether telemetry events are emitted and logged for visitor intelligence
  operations. When disabled, telemetry functions execute but events are not logged.

  ## Examples

      FeatureControl.telemetry_enabled?("workspace_123")  # => true/false

  ## Returns

  - `true` - Telemetry enabled for this workspace
  - `false` - Telemetry disabled (default) or workspace not in rollout
  """
  @spec telemetry_enabled?(workspace_id()) :: boolean()
  def telemetry_enabled?(workspace_id) when is_binary(workspace_id) do
    # Must have both master flag AND telemetry flag enabled
    enabled?(workspace_id) and check_flag(@vi_telemetry_enabled_flag, workspace_id)
  end

  def telemetry_enabled?(_), do: false

  @doc """
  Get current feature flag status for debugging and monitoring.

  Returns status of all VI-related flags for a workspace.

  ## Examples

      FeatureControl.status("workspace_123")
      # => %{
      #   vi_enabled: true,
      #   vi_ingest_enabled: true,
      #   vi_enrichment_enabled: false,
      #   vi_inference_enabled: false,
      #   vi_rate_limiting_enabled: true,
      #   vi_telemetry_enabled: true
      # }

  ## Returns

  Map with current flag states for the workspace.
  """
  @spec status(workspace_id()) :: map()
  def status(workspace_id) when is_binary(workspace_id) do
    %{
      vi_enabled: check_flag(@vi_enabled_flag, workspace_id),
      vi_ingest_enabled: check_flag(@vi_ingest_enabled_flag, workspace_id),
      vi_enrichment_enabled: check_flag(@vi_enrichment_enabled_flag, workspace_id),
      vi_inference_enabled: check_flag(@vi_inference_enabled_flag, workspace_id),
      vi_rate_limiting_enabled: check_flag(@vi_rate_limiting_enabled_flag, workspace_id),
      vi_telemetry_enabled: check_flag(@vi_telemetry_enabled_flag, workspace_id)
    }
  end

  def status(_), do: %{}

  # Private helper functions

  @spec check_flag(atom(), workspace_id()) :: boolean()
  defp check_flag(flag_name, workspace_id) do
    try do
      # Use workspace_id as user context for per-workspace overrides
      FeatureFlags.enabled?(flag_name, workspace_id)
    rescue
      # Graceful degradation on any ETS/system errors
      error ->
        Logger.warning("FeatureControl flag check failed",
          flag: flag_name,
          workspace_id: workspace_id,
          error: inspect(error)
        )
        false
    catch
      # Graceful degradation on any ETS/system errors
      kind, reason ->
        Logger.warning("FeatureControl flag check crashed",
          flag: flag_name,
          workspace_id: workspace_id,
          kind: kind,
          reason: inspect(reason)
        )
        false
    end
  end
end