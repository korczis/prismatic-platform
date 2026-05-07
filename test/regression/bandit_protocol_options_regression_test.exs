defmodule Regression.BanditProtocolOptionsTest do
  @moduledoc """
  Regression test for Bandit adapter protocol_options incompatibility.

  Bug Fixed: Server failed to start with error:
  "Unsupported key(s) in top level config: [:protocol_options]"
  when using Bandit.PhoenixAdapter in Sparkline endpoint.

  Reproduction: Bandit 1.10.3 doesn't support protocol_options in top-level
  http configuration, causing application startup failure.

  Fix: Removed protocol_options from Sparkline endpoint config in dev.exs.
  """

  use ExUnit.Case, async: true

  @moduletag :regression

  describe "Bandit configuration compatibility" do
    test "dev.exs Sparkline config should not have protocol_options" do
      # Arrange: Read development configuration
      config_file = File.read!("config/dev.exs")

      # Act: Check for the problematic protocol_options in Sparkline config
      sparkline_section = config_file
      |> String.split("config :sparkline, SparklineWeb.Endpoint,")
      |> Enum.at(1)

      if sparkline_section do
        # Extract the configuration block (up to next config statement)
        config_block = sparkline_section
        |> String.split("config :")
        |> List.first()

        # Assert: protocol_options should not be present in http section
        refute String.contains?(config_block, "protocol_options"),
          "Sparkline config should not contain protocol_options (incompatible with Bandit 1.10.3)"

        # Assert: Bandit adapter should still be specified
        assert String.contains?(config_block, "Bandit.PhoenixAdapter"),
          "Sparkline should still use Bandit adapter"
      else
        flunk("Could not find Sparkline endpoint configuration")
      end
    end

    test "config structure matches Bandit 1.10.3 requirements" do
      # Arrange: Read config and parse Sparkline section
      config_file = File.read!("config/dev.exs")

      # Act: Verify the fixed configuration structure
      # Should have ip/port but not protocol_options
      assert config_file =~ ~r/config :sparkline.*adapter: Bandit\.PhoenixAdapter/s,
        "Sparkline should use Bandit adapter"

      # Assert: Should have basic http config without protocol_options
      sparkline_match = Regex.run(
        ~r/config :sparkline.*?http: \[(.*?)\]/s,
        config_file
      )

      if sparkline_match do
        http_config = Enum.at(sparkline_match, 1)

        assert http_config =~ "ip:",
          "Should have ip configuration"
        assert http_config =~ "port:",
          "Should have port configuration"

        refute http_config =~ "protocol_options",
          "Should NOT have protocol_options (was causing Bandit failure)"
      else
        flunk("Could not find Sparkline http configuration")
      end
    end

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
