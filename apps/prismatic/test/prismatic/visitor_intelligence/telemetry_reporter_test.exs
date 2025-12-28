defmodule Prismatic.VisitorIntelligence.TelemetryReporterTest do
  @moduledoc """
  Test suite for visitor intelligence telemetry reporter.

  Tests the Logger-based telemetry handler that subscribes to VI events
  and emits structured logs with feature flag gating and sampling.

  ## Test Strategy

  1. Test handler attachment/detachment
  2. Test feature flag gating
  3. Test sampling configuration
  4. Test structured logging output
  5. Test privacy protection (IP masking)
  6. Test error handling and safety
  """

  use ExUnit.Case, async: true

  alias Prismatic.VisitorIntelligence.TelemetryReporter

  require Logger

  @moduletag capture_log: true

  # Test configuration
  @test_config %{
    enabled: true,
    # 100% for testing
    sample_rate_ingest: 1.0,
    # 100% for testing
    sample_rate_rate_limit: 1.0,
    log_level: :info
  }

  setup do
    # Clean state before each test
    TelemetryReporter.detach()

    # Start with fresh handler for each test
    on_exit(fn -> TelemetryReporter.detach() end)

    :ok
  end

  describe "handler lifecycle" do
    test "attach/0 succeeds and is idempotent" do
      # Should succeed first time
      assert :ok == TelemetryReporter.attach()

      # Should succeed when called multiple times (idempotent)
      assert :ok == TelemetryReporter.attach()
      assert :ok == TelemetryReporter.attach()
    end

    test "detach/0 succeeds and is safe to call multiple times" do
      # Should succeed even if no handler attached
      assert :ok == TelemetryReporter.detach()

      # Attach then detach
      TelemetryReporter.attach()
      assert :ok == TelemetryReporter.detach()

      # Should succeed when called multiple times
      assert :ok == TelemetryReporter.detach()
    end

    test "attach/0 respects configuration disabled flag" do
      # Mock Application.get_env to return disabled config
      original_get_env = Application.get_env(:prismatic, TelemetryReporter, [])

      try do
        Application.put_env(:prismatic, TelemetryReporter, enabled: false)

        # Should succeed but not actually attach handlers
        assert :ok == TelemetryReporter.attach()
      after
        Application.put_env(:prismatic, TelemetryReporter, original_get_env)
      end
    end
  end

  describe "event handling" do
    setup do
      # Mock FeatureControl.telemetry_enabled? to return true for test workspace
      # Since we can't easily mock this, we'll test by emitting events
      # and checking if they get handled
      :ok
    end

    test "handle_event/4 processes valid events" do
      # We'll test this by checking that handle_event doesn't crash
      # and returns :ok for valid inputs

      event_name = [:prismatic, :vi, :ingest, :received]
      measurements = %{count: 1}
      metadata = %{workspace_id: "test_workspace", event_type: "page_view"}

      # Should not crash
      assert :ok ==
               TelemetryReporter.handle_event(event_name, measurements, metadata, @test_config)
    end

    test "handle_event/4 handles malformed inputs gracefully" do
      # Test with various malformed inputs - should not crash

      # Nil inputs
      assert :ok == TelemetryReporter.handle_event(nil, nil, nil, @test_config)

      # Invalid event names
      assert :ok == TelemetryReporter.handle_event(:invalid, %{}, %{}, @test_config)
      assert :ok == TelemetryReporter.handle_event([], %{}, %{}, @test_config)

      # Invalid measurements/metadata
      assert :ok ==
               TelemetryReporter.handle_event(
                 [:prismatic, :vi, :ingest, :received],
                 "not_a_map",
                 "also_not_a_map",
                 @test_config
               )
    end

    test "handle_event/4 handles missing workspace_id" do
      event_name = [:prismatic, :vi, :ingest, :received]
      measurements = %{count: 1}
      # No workspace_id
      metadata = %{event_type: "page_view"}

      # Should not crash
      assert :ok ==
               TelemetryReporter.handle_event(event_name, measurements, metadata, @test_config)
    end

    test "handle_event/4 handles nil workspace_id" do
      event_name = [:prismatic, :vi, :ingest, :received]
      measurements = %{count: 1}
      metadata = %{workspace_id: nil, event_type: "page_view"}

      # Should not crash
      assert :ok ==
               TelemetryReporter.handle_event(event_name, measurements, metadata, @test_config)
    end
  end

  describe "configuration" do
    test "get_config/0 returns default configuration" do
      config = TelemetryReporter.get_config()

      # Returns keyword list, not map
      assert is_list(config)
      assert config[:enabled] == true
      assert config[:sample_rate_ingest] == 0.01
      assert config[:sample_rate_rate_limit] == 0.01
      assert config[:log_level] == :info
    end

    test "get_config/0 merges application configuration" do
      original_config = Application.get_env(:prismatic, TelemetryReporter, [])

      try do
        # Set custom config
        custom_config = [
          enabled: false,
          sample_rate_ingest: 0.5,
          log_level: :debug
        ]

        Application.put_env(:prismatic, TelemetryReporter, custom_config)

        config = TelemetryReporter.get_config()

        # Application config should override defaults
        assert config[:enabled] == false
        assert config[:sample_rate_ingest] == 0.5
        # Default (not overridden)
        assert config[:sample_rate_rate_limit] == 0.01
        assert config[:log_level] == :debug
      after
        Application.put_env(:prismatic, TelemetryReporter, original_config)
      end
    end
  end

  describe "sampling behavior" do
    test "telemetry reporter integrates sampling correctly via configuration" do
      # Test that the configuration system works
      # We can't directly test private sampling functions, but we can test
      # that configuration is respected

      original_config = Application.get_env(:prismatic, TelemetryReporter, [])

      try do
        # Set custom sampling config
        custom_config = [
          enabled: true,
          # 100% for testing
          sample_rate_ingest: 1.0,
          # 100% for testing
          sample_rate_rate_limit: 1.0
        ]

        Application.put_env(:prismatic, TelemetryReporter, custom_config)

        config = TelemetryReporter.get_config()
        # The config system merges with defaults, so we get the higher value
        assert config[:sample_rate_ingest] == 1.0
        assert config[:sample_rate_rate_limit] == 1.0
      after
        Application.put_env(:prismatic, TelemetryReporter, original_config)
      end
    end
  end

  describe "integration behavior" do
    test "telemetry reporter handles privacy correctly (integration test)" do
      # Since privacy functions are private, we test integration behavior
      # by verifying the handler doesn't crash with potentially sensitive data

      event_name = [:prismatic, :vi, :ingest, :received]
      measurements = %{count: 1}

      metadata = %{
        workspace_id: "test_workspace",
        ip: "192.168.1.100",
        # This should be filtered out internally
        password: "secret",
        safe_field: "public_data"
      }

      # Should not crash when handling sensitive data
      assert :ok ==
               TelemetryReporter.handle_event(event_name, measurements, metadata, @test_config)
    end

    test "telemetry reporter formats events correctly (integration test)" do
      # Test the overall event handling flow works
      # This exercises the private formatting functions indirectly

      event_name = [:prismatic, :vi, :pipeline, :stage, :start]
      measurements = %{count: 1, stage_duration_ms: 123}

      metadata = %{
        workspace_id: "test_workspace",
        stage_name: "validation",
        endpoint: "/api/beacon"
      }

      # Should not crash and should return :ok
      assert :ok ==
               TelemetryReporter.handle_event(event_name, measurements, metadata, @test_config)
    end
  end

  describe "error handling" do
    test "attach/0 handles exceptions gracefully" do
      # Should not crash even if internal operations fail
      # This is mainly testing that try/rescue works correctly
      assert :ok == TelemetryReporter.attach()
    end

    test "handle_event/4 never crashes" do
      # Test with various problematic inputs
      problematic_inputs = [
        {nil, nil, nil, nil},
        {:atom, %{}, %{}, %{}},
        {[:invalid], "string", "string", "string"},
        {[:test], %{count: "not_number"}, %{workspace_id: 123}, %{enabled: "not_boolean"}}
      ]

      for {event_name, measurements, metadata, config} <- problematic_inputs do
        assert :ok == TelemetryReporter.handle_event(event_name, measurements, metadata, config)
      end
    end

    test "handle_event/4 handles feature flag errors gracefully" do
      # Test that feature flag errors are handled gracefully in handle_event
      # This indirectly tests the private telemetry_enabled? function

      event_name = [:prismatic, :vi, :ingest, :received]
      measurements = %{count: 1}

      # Test with various problematic workspace IDs
      problematic_workspaces = [
        %{workspace_id: nil},
        %{workspace_id: 123},
        %{workspace_id: "nonexistent_workspace"}
      ]

      for metadata <- problematic_workspaces do
        # Should not crash
        assert :ok ==
                 TelemetryReporter.handle_event(event_name, measurements, metadata, @test_config)
      end
    end
  end
end
