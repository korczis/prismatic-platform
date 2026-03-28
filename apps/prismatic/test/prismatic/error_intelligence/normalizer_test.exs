defmodule Prismatic.ErrorIntelligence.NormalizerTest do
  use ExUnit.Case, async: true

  alias Prismatic.ErrorIntelligence.Normalizer

  describe "normalize/1" do
    test "normalizes valid frontend_js payload" do
      raw = %{
        "message" => "TypeError: Cannot read property 'foo' of undefined",
        "source" => "frontend_js",
        "stack" => "at app.js:42:10",
        "file" => "/assets/js/app.js",
        "line" => 42,
        "column" => 10,
        "route" => "/dashboard",
        "url" => "https://example.com/dashboard",
        "user_agent" => "Mozilla/5.0"
      }

      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.message == "TypeError: Cannot read property 'foo' of undefined"
      assert normalized.source == :frontend_js
      assert normalized.file == "/assets/js/app.js"
      assert normalized.line == 42
      assert normalized.column == 10
      assert normalized.route == "/dashboard"
      assert is_binary(normalized.fingerprint)
      assert String.length(normalized.fingerprint) == 64
    end

    test "normalizes service_worker payload" do
      raw = %{
        "message" => "Failed to execute 'put' on 'Cache': Request method 'POST' is unsupported",
        "source" => "service_worker",
        "sw_request_url" => "/api/data",
        "sw_method" => "POST",
        "sw_strategy" => "networkFirst",
        "sw_cache_name" => "prismatic-v2"
      }

      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.source == :service_worker
      assert normalized.sw_method == "POST"
      assert normalized.sw_strategy == "networkFirst"
    end

    test "normalizes ui_wiring payload" do
      raw = %{
        "message" => "Drawer with id sidebar-navigation not found",
        "source" => "ui_wiring",
        "target_id" => "sidebar-navigation",
        "component_id" => "toggle-btn"
      }

      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.source == :ui_wiring
      assert normalized.target_id == "sidebar-navigation"
    end

    test "returns error for missing message" do
      assert {:error, :missing_message} = Normalizer.normalize(%{"source" => "frontend_js"})
    end

    test "returns error for empty message" do
      assert {:error, :missing_message} =
               Normalizer.normalize(%{"message" => "", "source" => "frontend_js"})
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_payload} = Normalizer.normalize("not a map")
    end

    test "defaults to :unknown source for unrecognized sources" do
      raw = %{"message" => "test", "source" => "totally_invalid_source_xyz"}
      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.source == :unknown
    end

    test "defaults to :unknown source when source missing" do
      raw = %{"message" => "test"}
      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.source == :unknown
    end

    test "extracts viewport dimensions" do
      raw = %{
        "message" => "test",
        "source" => "frontend_js",
        "viewport" => %{"width" => 1920, "height" => 1080}
      }

      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.viewport == %{width: 1920, height: 1080}
    end

    test "handles invalid viewport gracefully" do
      raw = %{"message" => "test", "source" => "frontend_js", "viewport" => "invalid"}
      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert normalized.viewport == nil
    end

    test "generates timestamp" do
      raw = %{"message" => "test", "source" => "frontend_js"}
      assert {:ok, normalized} = Normalizer.normalize(raw)
      assert %DateTime{} = normalized.timestamp
    end
  end

  describe "redact/1" do
    test "redacts Bearer tokens" do
      assert Normalizer.redact("Bearer ***REMOVED***") =~ "[REDACTED]"
    end

    test "redacts API keys" do
      assert Normalizer.redact("api_key=***REMOVED***") =~ "[REDACTED]"
    end

    test "redacts password values" do
      assert Normalizer.redact("password=mysecretpassword123") =~ "[REDACTED]"
    end

    test "preserves non-sensitive strings" do
      assert Normalizer.redact("TypeError: Cannot read property 'foo'") ==
               "TypeError: Cannot read property 'foo'"
    end

    test "handles nil" do
      assert Normalizer.redact(nil) == nil
    end
  end
end
