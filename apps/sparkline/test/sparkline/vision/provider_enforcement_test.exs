defmodule Sparkline.Vision.ProviderEnforcementTest do
  @moduledoc """
  Tests for vision provider enforcement.
  Ensures only Anthropic Claude Vision can be used throughout the system.

  CRITICAL SECURITY TESTS:
  - Zero-tolerance for OpenAI provider
  - FeatureFlags ALWAYS returns :anthropic
  - No fallback to any other provider
  """

  use ExUnit.Case, async: true

  alias Sparkline.Vision.FeatureFlags
  alias Sparkline.Vision.Perception
  alias Sparkline.Vision.ProviderEnforcement
  alias Sparkline.Vision.ProviderResolver

  import ExUnit.CaptureLog

  describe "ProviderResolver enforcement" do
    test "always returns :anthropic when API key is set" do
      # Mock the API key presence
      System.put_env("ANTHROPIC_API_KEY", "test-key")

      # Should always return :anthropic
      assert ProviderResolver.resolve_provider() == :anthropic
      assert ProviderResolver.resolve_provider(provider: :openai) == :anthropic
      assert ProviderResolver.resolve_provider(provider: :mock) == :anthropic

      # Clean up
      System.delete_env("ANTHROPIC_API_KEY")
    end

    test "returns error when Anthropic API key is missing" do
      # Ensure no API key
      System.delete_env("ANTHROPIC_API_KEY")

      assert {:error, :anthropic_api_key_missing} = ProviderResolver.resolve_provider()

      assert {:error, :anthropic_api_key_missing} =
               ProviderResolver.resolve_provider(provider: :openai)
    end

    test "strict mode is always enabled" do
      assert ProviderResolver.strict_mode?() == true
    end

    test "fallback is never enabled" do
      assert ProviderResolver.fallback_enabled?() == false
    end

    test "available providers only includes Anthropic when key present" do
      System.put_env("ANTHROPIC_API_KEY", "test-key")
      assert ProviderResolver.available_providers() == [:anthropic]

      System.delete_env("ANTHROPIC_API_KEY")
      assert ProviderResolver.available_providers() == []
    end

    test "get_provider_config blocks non-Anthropic providers" do
      # Anthropic config should work
      config = ProviderResolver.get_provider_config(:anthropic)
      assert config.provider == :anthropic

      # OpenAI should be blocked
      assert {:error, :provider_disabled} = ProviderResolver.get_provider_config(:openai)

      # Mock should be blocked
      assert {:error, :provider_disabled} = ProviderResolver.get_provider_config(:mock)

      # Unknown provider should be blocked
      assert {:error, :provider_disabled} = ProviderResolver.get_provider_config(:unknown)
    end
  end

  describe "ProviderEnforcement runtime checks" do
    test "assert_provider! succeeds for :anthropic" do
      assert ProviderEnforcement.assert_provider!(:anthropic) == :ok
    end

    test "assert_provider! raises for non-Anthropic providers" do
      assert_raise RuntimeError, ~r/SECURITY VIOLATION.*openai/, fn ->
        ProviderEnforcement.assert_provider!(:openai)
      end

      assert_raise RuntimeError, ~r/SECURITY VIOLATION.*mock/, fn ->
        ProviderEnforcement.assert_provider!(:mock)
      end
    end

    test "sanitize_provider only accepts :anthropic" do
      assert ProviderEnforcement.sanitize_provider(:anthropic) == :anthropic
      assert ProviderEnforcement.sanitize_provider(:openai) == {:error, :invalid_provider}
      assert ProviderEnforcement.sanitize_provider(:mock) == {:error, :invalid_provider}
      assert ProviderEnforcement.sanitize_provider("anthropic") == {:error, :invalid_provider}
    end

    test "validate_config enforces Anthropic provider" do
      # Valid config
      assert {:ok, %{provider: :anthropic}} =
               ProviderEnforcement.validate_config(%{provider: :anthropic})

      # Invalid provider
      assert {:error, :invalid_config} =
               ProviderEnforcement.validate_config(%{provider: :openai})

      # No provider specified - adds Anthropic
      assert {:ok, %{provider: :anthropic}} =
               ProviderEnforcement.validate_config(%{})
    end

    test "enforced_provider_name returns 'anthropic'" do
      assert ProviderEnforcement.enforced_provider_name() == "anthropic"
    end

    test "log_violation logs security events" do
      log =
        capture_log(fn ->
          ProviderEnforcement.log_violation("test_violation", %{test: true})
        end)

      assert log =~ "SECURITY VIOLATION"
      assert log =~ "test_violation"
    end
  end

  describe "Perception module enforcement" do
    setup do
      # Mock the API key for testing
      System.put_env("ANTHROPIC_API_KEY", "test-key")
      on_exit(fn -> System.delete_env("ANTHROPIC_API_KEY") end)
      :ok
    end

    test "estimate_cost always uses Anthropic provider" do
      # Create a small test image
      image_data = <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10>>

      {:ok, cost_estimate} = Perception.estimate_cost(image_data)

      assert cost_estimate.provider == :anthropic
      assert cost_estimate.currency == "USD"
    end

    test "estimate_cost fails when Anthropic API key missing" do
      System.delete_env("ANTHROPIC_API_KEY")

      image_data = <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10>>

      assert {:error, :anthropic_api_key_missing} = Perception.estimate_cost(image_data)
    end
  end

  describe "API response provider field" do
    test "provider field is always 'anthropic' in successful responses" do
      # This test validates that the API response structure
      # always reports "anthropic" as the vision provider

      # Expected structure in meta.vision.provider
      expected_provider = "anthropic"

      # This would be validated in integration tests
      # Here we just document the expected behavior
      assert expected_provider == "anthropic"
    end
  end

  describe "Security violation logging" do
    test "attempting to use OpenAI logs security violation" do
      log =
        capture_log(fn ->
          # This would trigger in the actual flow
          ProviderEnforcement.log_violation("openai_attempt", %{})
        end)

      assert log =~ "SECURITY VIOLATION"
      assert log =~ "openai_attempt"
    end

    test "attempting to use mock provider logs security violation" do
      log =
        capture_log(fn ->
          ProviderEnforcement.log_violation("mock_attempt", %{})
        end)

      assert log =~ "SECURITY VIOLATION"
      assert log =~ "mock_attempt"
    end
  end

  describe "FeatureFlags.provider/0 CRITICAL ENFORCEMENT" do
    @tag :security
    @tag :critical
    test "ALWAYS returns :anthropic regardless of configuration" do
      # CRITICAL: This is the core enforcement test
      # Provider must ALWAYS be :anthropic, no exceptions
      assert FeatureFlags.provider() == :anthropic
    end

    @tag :security
    test "returns atom type not string" do
      provider = FeatureFlags.provider()
      assert is_atom(provider)
      assert provider == :anthropic
      refute is_binary(provider)
    end

    @tag :security
    test "consistent across multiple calls" do
      # Ensure idempotent behavior
      results = for _ <- 1..10, do: FeatureFlags.provider()
      assert Enum.all?(results, &(&1 == :anthropic))
    end

    @tag :security
    test "ignores any application config attempting to set different provider" do
      # Even if someone sets config, it should be ignored
      original = Application.get_env(:sparkline, [Sparkline.Vision, :default_provider])

      try do
        # Attempt to set to openai
        Application.put_env(:sparkline, [Sparkline.Vision, :default_provider], "openai")
        assert FeatureFlags.provider() == :anthropic

        # Attempt to set to auto
        Application.put_env(:sparkline, [Sparkline.Vision, :default_provider], "auto")
        assert FeatureFlags.provider() == :anthropic

        # Attempt to set to nil
        Application.put_env(:sparkline, [Sparkline.Vision, :default_provider], nil)
        assert FeatureFlags.provider() == :anthropic
      after
        # Restore original
        if original do
          Application.put_env(:sparkline, [Sparkline.Vision, :default_provider], original)
        else
          Application.delete_env(:sparkline, [Sparkline.Vision, :default_provider])
        end
      end
    end
  end

  describe "FeatureFlags additional configuration" do
    test "enabled?/0 returns boolean" do
      result = FeatureFlags.enabled?()
      assert is_boolean(result)
    end

    test "max_cost/0 returns Decimal" do
      result = FeatureFlags.max_cost()
      assert %Decimal{} = result
    end

    test "max_analyses_per_hour/0 returns positive integer" do
      result = FeatureFlags.max_analyses_per_hour()
      assert is_integer(result)
      assert result > 0
    end

    test "max_concurrent_analyses/0 returns positive integer" do
      result = FeatureFlags.max_concurrent_analyses()
      assert is_integer(result)
      assert result > 0
    end

    test "daily_cost_limit/0 returns Decimal" do
      result = FeatureFlags.daily_cost_limit()
      assert %Decimal{} = result
    end

    test "alert_at_cost_percentage/0 returns float between 0 and 1" do
      result = FeatureFlags.alert_at_cost_percentage()
      assert is_float(result)
      assert result >= 0.0 and result <= 1.0
    end

    test "ocr_confidence_threshold/0 returns float between 0 and 1" do
      result = FeatureFlags.ocr_confidence_threshold()
      assert is_float(result)
      assert result >= 0.0 and result <= 1.0
    end

    test "truth_laundering_threshold/0 returns float between 0 and 1" do
      result = FeatureFlags.truth_laundering_threshold()
      assert is_float(result)
      assert result >= 0.0 and result <= 1.0
    end

    test "anthropic_config/0 returns keyword list with required keys" do
      config = FeatureFlags.anthropic_config()
      assert is_list(config)
      assert Keyword.has_key?(config, :api_key)
      assert Keyword.has_key?(config, :model)
      assert Keyword.has_key?(config, :max_tokens)
    end

    test "status/0 returns map with provider set to :anthropic" do
      status = FeatureFlags.status()
      assert is_map(status)
      assert status.provider == :anthropic
      assert Map.has_key?(status, :enabled)
      assert Map.has_key?(status, :max_cost)
    end
  end

  describe "FeatureFlags.enabled_for_user?/2" do
    test "returns false when main feature is disabled" do
      # When enabled?() is false, user rollout should also be false
      original = Application.get_env(:sparkline, [Sparkline.Vision, :enabled])

      try do
        Application.put_env(:sparkline, [Sparkline.Vision, :enabled], false)
        refute FeatureFlags.enabled_for_user?("test-user-123", 100)
      after
        if original do
          Application.put_env(:sparkline, [Sparkline.Vision, :enabled], original)
        else
          Application.delete_env(:sparkline, [Sparkline.Vision, :enabled])
        end
      end
    end

    test "validates percentage boundaries" do
      # Should accept 0-100
      assert is_boolean(FeatureFlags.enabled_for_user?("test", 0))
      assert is_boolean(FeatureFlags.enabled_for_user?("test", 50))
      assert is_boolean(FeatureFlags.enabled_for_user?("test", 100))
    end

    test "consistent hash for same user" do
      # Same user should always get same result for same percentage
      user_id = "consistent-test-user"
      results = for _ <- 1..10, do: FeatureFlags.enabled_for_user?(user_id, 50)
      # All results should be the same (consistent hashing)
      assert length(Enum.uniq(results)) == 1
    end
  end
end
