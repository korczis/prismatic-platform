# TACH:PROPERTY_OK - Pure function module, property tests in test/
# KNOW:INTERNAL - Internal infrastructure module
defmodule Prismatic.ErrorIntelligence.Classifier do
  @moduledoc """
  Classifies frontend/runtime error events by severity, impact,
  probable cause, and suggested remediation.

  Classification is rule-based using pattern matching on error message
  content, source type, HTTP status codes, and contextual metadata.

  ## Severity Levels

  - `:critical` - Service completely broken, user cannot proceed
  - `:high` - Major feature broken, significant user impact
  - `:medium` - Feature degraded but usable
  - `:low` - Minor issue, cosmetic or non-blocking
  - `:noisy` - Known noise (extensions, crawlers, irrelevant)

  ## Impact Classifications

  - `:user_blocking` - User cannot complete their task
  - `:degraded` - Feature works but with reduced quality
  - `:cosmetic` - Visual glitch, no functional impact
  - `:operator_only` - Only visible to ops/dev, not end users

  ## Probable Causes

  - `:invalid_cache_strategy` - Service worker caching non-cacheable request
  - `:missing_dom_target` - Flowbite/component targeting non-existent element
  - `:backend_unavailable` - Server returned 5xx or timed out
  - `:stale_manifest` - Asset hash mismatch after deploy
  - `:asset_mismatch` - JS/CSS resource failed to load
  - `:broken_liveview_hook` - LiveView JS hook error
  - `:extension_interference` - Browser extension causing error
  - `:unknown` - Cannot determine cause

  ## Examples

      iex> event = %{source: :service_worker, message: "Failed to execute 'put' on 'Cache': Request method 'POST' is unsupported"}
      iex> result = Prismatic.ErrorIntelligence.Classifier.classify(event)
      iex> result.probable_cause
      :invalid_cache_strategy

  """

  @type t :: term()

  @type classification :: %{
          severity: :critical | :high | :medium | :low | :noisy,
          impact: :user_blocking | :degraded | :cosmetic | :operator_only,
          probable_cause: atom(),
          suggested_fix: String.t(),
          auto_fix_available: boolean(),
          seo_impact: boolean(),
          ux_impact: boolean()
        }

  # Known browser extension error patterns
  # credo:disable-for-lines:10 Credo.Check.Readability.StringSigils
  @extension_patterns [
    ~r/chrome-extension:\/\//i,
    ~r/moz-extension:\/\//i,
    ~r/safari-extension:\/\//i,
    ~r/ResizeObserver loop/i,
    ~r/Script error\.\s*$/i,
    ~r/^Script error$/i,
    ~r/instantSearchSDKJSBridgeClearHighlight/i,
    ~r/zaloJSV2/i,
    ~r/UCBrowser/i,
    ~r/__gCrWeb/i
  ]

  @doc """
  Classify an error event into severity, impact, cause, and suggested fix.

  ## Parameters

  - `event` - Normalized error event map with `:source`, `:message`, and optional metadata.

  ## Returns

  A classification map.

  ## Examples

      iex> result = Prismatic.ErrorIntelligence.Classifier.classify(%{source: :network, message: "503", network_status: 503})
      iex> result.probable_cause
      :backend_unavailable

  """
  @spec classify(map()) :: classification()
  def classify(event) when is_map(event) do
    message = Map.get(event, :message, "")
    source = Map.get(event, :source, :unknown)

    cond do
      extension_noise?(message, Map.get(event, :file, "")) ->
        %{
          severity: :noisy,
          impact: :operator_only,
          probable_cause: :extension_interference,
          suggested_fix: "Browser extension interference. No action needed.",
          auto_fix_available: false,
          seo_impact: false,
          ux_impact: false
        }

      cache_strategy_error?(message, source) ->
        %{
          severity: :medium,
          impact: :degraded,
          probable_cause: :invalid_cache_strategy,
          suggested_fix:
            "Service worker attempted to cache a non-GET request. Fix: filter by request method before cache.put().",
          auto_fix_available: true,
          seo_impact: false,
          ux_impact: true
        }

      missing_dom_target?(message, source) ->
        %{
          severity: :low,
          impact: :cosmetic,
          probable_cause: :missing_dom_target,
          suggested_fix:
            "Flowbite component targets a non-existent DOM element. Fix: verify data-drawer-target/data-modal-target matches actual element ID.",
          auto_fix_available: false,
          seo_impact: false,
          ux_impact: true
        }

      backend_unavailable?(message, source, event) ->
        %{
          severity: :high,
          impact: :user_blocking,
          probable_cause: :backend_unavailable,
          suggested_fix:
            "Server returned 5xx. Check backend health, deployment status, and resource availability.",
          auto_fix_available: false,
          seo_impact: true,
          ux_impact: true
        }

      stale_manifest?(message) ->
        %{
          severity: :medium,
          impact: :degraded,
          probable_cause: :stale_manifest,
          suggested_fix:
            "Asset version mismatch detected. User may need hard refresh, or a deploy left stale assets.",
          auto_fix_available: false,
          seo_impact: false,
          ux_impact: true
        }

      asset_load_failure?(message, source) ->
        %{
          severity: :medium,
          impact: :degraded,
          probable_cause: :asset_mismatch,
          suggested_fix:
            "JS/CSS resource failed to load. Check CDN, asset pipeline, and deployment status.",
          auto_fix_available: false,
          seo_impact: false,
          ux_impact: true
        }

      liveview_hook_error?(message, source) ->
        %{
          severity: :medium,
          impact: :degraded,
          probable_cause: :broken_liveview_hook,
          suggested_fix:
            "LiveView JS hook threw an error. Check hook mounted/updated/destroyed lifecycle.",
          auto_fix_available: false,
          seo_impact: false,
          ux_impact: true
        }

      true ->
        classify_generic(message, source)
    end
  end

  # Pattern matchers

  @spec extension_noise?(String.t(), String.t() | nil) :: boolean()
  defp extension_noise?(message, file) do
    Enum.any?(@extension_patterns, &Regex.match?(&1, message)) ||
      (is_binary(file) && String.contains?(file, "-extension://"))
  end

  @spec cache_strategy_error?(String.t(), atom()) :: boolean()
  defp cache_strategy_error?(message, source) do
    source == :service_worker ||
      (String.contains?(message, "Cache") && String.contains?(message, "unsupported")) ||
      (String.contains?(message, "cache.put") && String.contains?(message, "POST"))
  end

  @spec missing_dom_target?(String.t(), atom()) :: boolean()
  defp missing_dom_target?(message, source) do
    source == :ui_wiring ||
      (String.contains?(message, "not found") &&
         (String.contains?(message, "drawer") || String.contains?(message, "modal") ||
            String.contains?(message, "data-") || String.contains?(message, "target")))
  end

  @spec backend_unavailable?(String.t(), atom(), map()) :: boolean()
  defp backend_unavailable?(message, source, event) do
    status = Map.get(event, :network_status)

    (source == :network && is_integer(status) && status >= 500) ||
      String.contains?(message, "503") ||
      String.contains?(message, "502") ||
      String.contains?(message, "504") ||
      (String.contains?(message, "server responded") && String.contains?(message, "status"))
  end

  @spec stale_manifest?(String.t()) :: boolean()
  defp stale_manifest?(message) do
    (String.contains?(message, "Unexpected token") && String.contains?(message, ".js")) ||
      (String.contains?(message, "MIME type") && String.contains?(message, "text/html"))
  end

  @spec asset_load_failure?(String.t(), atom()) :: boolean()
  defp asset_load_failure?(message, _source) do
    String.contains?(message, "Failed to load resource") ||
      String.contains?(message, "net::ERR_") ||
      (String.contains?(message, "Loading chunk") && String.contains?(message, "failed"))
  end

  @spec liveview_hook_error?(String.t(), atom()) :: boolean()
  defp liveview_hook_error?(message, source) do
    source == :liveview ||
      (String.contains?(message, "hook") &&
         (String.contains?(message, "mounted") || String.contains?(message, "updated") ||
            String.contains?(message, "destroyed")))
  end

  @spec classify_generic(String.t(), atom()) :: classification()
  defp classify_generic(message, _source) do
    severity =
      cond do
        String.contains?(message, "TypeError") -> :medium
        String.contains?(message, "ReferenceError") -> :medium
        String.contains?(message, "SyntaxError") -> :high
        String.contains?(message, "RangeError") -> :medium
        true -> :low
      end

    %{
      severity: severity,
      impact: :degraded,
      probable_cause: :unknown,
      suggested_fix: "Review the error message and stack trace for debugging context.",
      auto_fix_available: false,
      seo_impact: false,
      ux_impact: severity == :high
    }
  end
end
