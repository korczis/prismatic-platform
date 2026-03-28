defmodule Prismatic.ErrorIntelligence.ClassifierTest do
  use ExUnit.Case, async: true

  alias Prismatic.ErrorIntelligence.Classifier

  describe "classify/1 - cache strategy errors" do
    test "classifies POST cache error as invalid_cache_strategy" do
      event = %{
        source: :service_worker,
        message: "Failed to execute 'put' on 'Cache': Request method 'POST' is unsupported"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :invalid_cache_strategy
      assert result.severity == :medium
      assert result.auto_fix_available == true
    end
  end

  describe "classify/1 - missing DOM targets" do
    test "classifies drawer not found as missing_dom_target" do
      event = %{
        source: :ui_wiring,
        message:
          "Drawer with id sidebar-navigation not found. Are you sure that the data-drawer-target attribute points to the correct drawer id?"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :missing_dom_target
      assert result.severity == :low
      assert result.ux_impact == true
    end

    test "classifies modal target mismatch" do
      event = %{
        source: :frontend_js,
        message: "Modal with id my-modal not found, check data-modal-target"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :missing_dom_target
    end
  end

  describe "classify/1 - backend unavailability" do
    test "classifies 503 as backend_unavailable" do
      event = %{
        source: :network,
        message: "Failed to load resource: the server responded with a status of 503",
        network_status: 503
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :backend_unavailable
      assert result.severity == :high
      assert result.impact == :user_blocking
      assert result.seo_impact == true
    end

    test "classifies 502 as backend_unavailable" do
      event = %{
        source: :network,
        message: "502 Bad Gateway",
        network_status: 502
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :backend_unavailable
    end
  end

  describe "classify/1 - extension noise" do
    test "classifies chrome extension errors as noisy" do
      event = %{
        source: :frontend_js,
        message: "Error in chrome-extension://abcdef/content.js",
        file: "chrome-extension://abcdef/content.js"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :extension_interference
      assert result.severity == :noisy
      assert result.impact == :operator_only
    end

    test "classifies ResizeObserver loop as noisy" do
      event = %{
        source: :frontend_js,
        message: "ResizeObserver loop completed with undelivered notifications."
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :extension_interference
      assert result.severity == :noisy
    end

    test "classifies 'Script error.' as noisy" do
      event = %{source: :frontend_js, message: "Script error."}
      result = Classifier.classify(event)
      assert result.probable_cause == :extension_interference
      assert result.severity == :noisy
    end
  end

  describe "classify/1 - stale manifest" do
    test "classifies MIME type mismatch as stale_manifest" do
      event = %{
        source: :frontend_js,
        message:
          "Refused to execute script from 'app.js' because its MIME type ('text/html') is not executable"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :stale_manifest
      assert result.severity == :medium
    end
  end

  describe "classify/1 - asset failures" do
    test "classifies failed resource load" do
      event = %{
        source: :network,
        message: "Failed to load resource: net::ERR_CONNECTION_REFUSED"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :asset_mismatch
    end

    test "classifies chunk loading failure" do
      event = %{
        source: :frontend_js,
        message: "Loading chunk 5 failed."
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :asset_mismatch
    end
  end

  describe "classify/1 - LiveView hooks" do
    test "classifies liveview source as broken_liveview_hook" do
      event = %{
        source: :liveview,
        message: "Hook error in mounted callback"
      }

      result = Classifier.classify(event)
      assert result.probable_cause == :broken_liveview_hook
    end
  end

  describe "classify/1 - generic errors" do
    test "classifies TypeError as medium severity" do
      event = %{source: :frontend_js, message: "TypeError: Cannot read properties of null"}
      result = Classifier.classify(event)
      assert result.severity == :medium
      assert result.probable_cause == :unknown
    end

    test "classifies SyntaxError as high severity" do
      event = %{source: :frontend_js, message: "SyntaxError: Unexpected token }"}
      result = Classifier.classify(event)
      assert result.severity == :high
    end

    test "classifies unknown error as low severity" do
      event = %{source: :frontend_js, message: "Something weird happened"}
      result = Classifier.classify(event)
      assert result.severity == :low
      assert result.probable_cause == :unknown
    end
  end

  describe "classify/1 - return structure" do
    test "always returns all required keys" do
      event = %{source: :frontend_js, message: "any error"}
      result = Classifier.classify(event)

      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :impact)
      assert Map.has_key?(result, :probable_cause)
      assert Map.has_key?(result, :suggested_fix)
      assert Map.has_key?(result, :auto_fix_available)
      assert Map.has_key?(result, :seo_impact)
      assert Map.has_key?(result, :ux_impact)

      assert result.severity in [:critical, :high, :medium, :low, :noisy]
      assert result.impact in [:user_blocking, :degraded, :cosmetic, :operator_only]
      assert is_binary(result.suggested_fix)
      assert is_boolean(result.auto_fix_available)
      assert is_boolean(result.seo_impact)
      assert is_boolean(result.ux_impact)
    end
  end
end
