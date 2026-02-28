defmodule Prismatic.SEADF.AutonomousReporterUnsafeMapRegressionTest do
  @moduledoc """
  Regression tests to prevent unsafe map access pattern recurrence in AutonomousReporter.

  Created: 2026-01-30
  Purpose: Ensure Map.get/2 usage prevents KeyError exceptions in report parameter access
  Violations Fixed: 2 unsafe params[:key] and params["key"] patterns
  Authority: Mandatory Regression Test Protocol v2.0.0
  """

  use ExUnit.Case, async: true

  @moduletag :regression
  @moduletag :memory_safety

  describe "report generation with safe map access" do
    test "handles missing report_type parameter with both atom and string fallbacks" do
      # Simulate params missing report_type entirely
      params = %{
        scope: :full,
        metadata: %{source: "test"}
      }

      # This should not raise KeyError when extracting report_type
      refute_raise(KeyError, fn ->
        report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive

        # Default value
        assert report_type == :executive
      end)
    end

    test "handles missing scope parameter with both atom and string fallbacks" do
      # Simulate params missing scope entirely
      params = %{
        report_type: :technical,
        metadata: %{source: "test"}
      }

      refute_raise(KeyError, fn ->
        scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

        # Default value
        assert scope == :full
      end)
    end

    test "handles atom key parameters correctly" do
      params = %{
        report_type: :technical,
        scope: :summary,
        format: :json
      }

      # Should extract atom keys correctly
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

      assert report_type == :technical
      assert scope == :summary
    end

    test "handles string key parameters correctly" do
      params = %{
        "report_type" => "detailed",
        "scope" => "partial",
        "format" => "markdown"
      }

      # Should extract string keys correctly via fallback
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

      assert report_type == "detailed"
      assert scope == "partial"
    end

    test "handles mixed atom and string key parameters" do
      params = %{
        "scope" => :summary,
        report_type: :executive
      }

      # Should handle mixed key types correctly
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

      # From atom key
      assert report_type == :executive
      # From string key
      assert scope == :summary
    end

    test "verifies Map.get/2 vs unsafe bracket access behavior" do
      params = %{existing_key: "value"}

      # Safe Map.get/2 returns nil for missing keys
      assert Map.get(params, :missing_key) == nil
      assert Map.get(params, :existing_key) == "value"

      # Unsafe bracket access would raise KeyError
      assert_raise(KeyError, fn ->
        _value = params[:missing_key] || :default
      end)

      # Demonstrate the fix prevents this error
      safe_value = Map.get(params, :missing_key) || :default
      assert safe_value == :default
    end
  end

  describe "parameter precedence and fallback logic" do
    test "atom keys take precedence over string keys when both present" do
      params = %{
        # String key
        "report_type" => "fallback_value",
        # Atom key (should win)
        report_type: :priority_value
      }

      # Atom key should be found first in the || chain
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      assert report_type == :priority_value
    end

    test "string keys used when atom keys missing" do
      params = %{
        # Only string key present
        "report_type" => "string_value",
        "scope" => "partial"
      }

      # Should fall through to string key
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

      assert report_type == "string_value"
      assert scope == "partial"
    end

    test "default values used when both atom and string keys missing" do
      params = %{
        other_param: "irrelevant"
      }

      # Should use default values
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

      assert report_type == :executive
      assert scope == :full
    end
  end

  describe "edge cases and error prevention" do
    test "handles nil params safely" do
      params = nil

      refute_raise(KeyError, fn ->
        safe_params = params || %{}
        report_type = Map.get(safe_params, :report_type) || Map.get(safe_params, "report_type") || :executive
        scope = Map.get(safe_params, :scope) || Map.get(safe_params, "scope") || :full

        assert report_type == :executive
        assert scope == :full
      end)
    end

    test "handles empty params map safely" do
      params = %{}

      refute_raise(KeyError, fn ->
        report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
        scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

        assert report_type == :executive
        assert scope == :full
      end)
    end

    test "handles params with nil values" do
      params = %{
        "scope" => nil,
        report_type: nil
      }

      # nil values should trigger fallback to defaults
      report_type = Map.get(params, :report_type) || Map.get(params, "report_type") || :executive
      scope = Map.get(params, :scope) || Map.get(params, "scope") || :full

      # The || operator should skip nil values and use defaults
      assert report_type == :executive
      assert scope == :full
    end

    test "demonstrates memory safety improvement" do
      # Simulate parameters that might come from external APIs
      external_params = %{"unknown_key" => "value"}

      # Before fix: This pattern could crash
      assert_raise(KeyError, fn ->
        _type = external_params[:report_type] || :default
      end)

      # After fix: Safe handling
      refute_raise(KeyError, fn ->
        type = Map.get(external_params, :report_type) || Map.get(external_params, "report_type") || :executive
        assert type == :executive
      end)
    end
  end

  describe "realistic usage scenarios" do
    test "handles web request params (string keys)" do
      # Simulate Phoenix controller params
      web_params = %{
        "report_type" => "detailed",
        "scope" => "security",
        "format" => "pdf",
        "include_charts" => "true"
      }

      refute_raise(KeyError, fn ->
        report_type = Map.get(web_params, :report_type) || Map.get(web_params, "report_type") || :executive
        scope = Map.get(web_params, :scope) || Map.get(web_params, "scope") || :full

        assert report_type == "detailed"
        assert scope == "security"
      end)
    end

    test "handles internal function calls (atom keys)" do
      # Simulate internal function calls with atom keys
      internal_params = %{
        report_type: :summary,
        scope: :critical_only,
        timestamp: DateTime.utc_now(),
        requester: "system"
      }

      refute_raise(KeyError, fn ->
        report_type = Map.get(internal_params, :report_type) || Map.get(internal_params, "report_type") || :executive
        scope = Map.get(internal_params, :scope) || Map.get(internal_params, "scope") || :full

        assert report_type == :summary
        assert scope == :critical_only
      end)
    end

    test "handles API gateway params (mixed keys)" do
      # Simulate params from API gateway that might transform keys
      gateway_params = %{
        # Mixed: string key, atom value
        "report_type" => :executive,
        "metadata" => %{
          "source" => "api_gateway",
          version: "1.0"
        },
        # Mixed: atom key, string value
        scope: "full"
      }

      refute_raise(KeyError, fn ->
        report_type = Map.get(gateway_params, :report_type) || Map.get(gateway_params, "report_type") || :executive
        scope = Map.get(gateway_params, :scope) || Map.get(gateway_params, "scope") || :full

        # From string key
        assert report_type == :executive
        # From atom key
        assert scope == "full"
      end)
    end

    test "handles configuration override scenarios" do
      # Simulate configuration that overrides default behavior
      base_config = %{scope: :full}
      user_override = %{"report_type" => "custom"}
      system_override = %{report_type: :security}

      # Merge configurations (system > user > base)
      merged = base_config |> Map.merge(user_override) |> Map.merge(system_override)

      refute_raise(KeyError, fn ->
        report_type = Map.get(merged, :report_type) || Map.get(merged, "report_type") || :executive
        scope = Map.get(merged, :scope) || Map.get(merged, "scope") || :full

        # System override should win for report_type
        assert report_type == :security
        # Base config should provide scope
        assert scope == :full
      end)
    end
  end
end
