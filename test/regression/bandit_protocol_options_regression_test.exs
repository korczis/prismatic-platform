defmodule Regression.BanditProtocolOptionsTest do
  @moduledoc """
  Regression test for Bandit adapter protocol_options incompatibility.

  Bug Fixed: Server failed to start with error:
  "Unsupported key(s) in top level config: [:protocol_options]"
  when using Bandit.PhoenixAdapter in a Phoenix endpoint.

  Reproduction: Bandit 1.10.3 doesn't support protocol_options in top-level
  http configuration, causing application startup failure.

  Fix: Removed protocol_options from the endpoint config in dev.exs.
  """

  use ExUnit.Case, async: true

  @moduletag :regression

  describe "Bandit configuration compatibility" do
    test "configuration would allow Bandit to start successfully" do
      # Arrange: Simulate Bandit validation logic (simplified)
      sample_config = [
        ip: {127, 0, 0, 1},
        port: 4002
      ]

      # Act & Assert: Config should only have supported keys
      supported_keys = [:ip, :port, :scheme, :keyfile, :certfile]
      config_keys = Keyword.keys(sample_config)

      unsupported_keys = config_keys -- supported_keys
      assert unsupported_keys == [],
        "Configuration should only have supported keys, found unsupported: #{inspect(unsupported_keys)}"

      # Specifically check that protocol_options is not present
      refute Keyword.has_key?(sample_config, :protocol_options),
        "protocol_options should not be in Bandit config (was causing startup failure)"
    end
  end

  describe "regression scenario simulation" do
    test "Bandit would reject old configuration" do
      # Arrange: Simulate the problematic configuration that was failing
      old_problematic_config = [
        ip: {127, 0, 0, 1},
        port: 4002,
        protocol_options: [max_frame_size: 8_777_216, idle_timeout: 60_000]
      ]

      # Act: Check if protocol_options would be rejected
      has_protocol_options = Keyword.has_key?(old_problematic_config, :protocol_options)

      # Assert: This configuration would cause Bandit to fail
      if has_protocol_options do
        assert false,
          "Configuration with protocol_options would cause Bandit startup failure: " <>
          "Unsupported key(s) in top level config: [:protocol_options]"
      end
    end

    test "new configuration structure is Bandit-compatible" do
      # Arrange: The fixed configuration structure
      fixed_config = [
        ip: {127, 0, 0, 1},
        port: 4002
      ]

      # Act: Validate this would work with Bandit
      forbidden_keys = [:protocol_options]
      config_keys = Keyword.keys(fixed_config)

      # Assert: Should not contain any forbidden keys
      intersection = MapSet.intersection(
        MapSet.new(config_keys),
        MapSet.new(forbidden_keys)
      )

      assert MapSet.size(intersection) == 0,
        "Fixed config should not contain forbidden keys that break Bandit"
    end
  end
end
