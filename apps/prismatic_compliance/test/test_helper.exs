ExUnit.start()

# Configure Mox for behaviour mocking
Mox.defmock(PrismaticCompliance.MockIRContext, for: PrismaticCompliance.Behaviours.IRContext)

Application.put_env(:prismatic_compliance, :ir_context, PrismaticCompliance.MockIRContext)

# Helper module for testing telemetry events
defmodule PrismaticCompliance.TestTelemetryHelper do
  @moduledoc """
  Helper for capturing and asserting on telemetry events in tests.
  """

  @doc """
  Attaches a test handler that sends events to the test process.

  ## Usage

      setup do
        test_pid = self()
        attach_telemetry_handler(test_pid)
        :ok
      end

  """
  def attach_telemetry_handler(test_pid, handler_id \\ nil) do
    handler_id = handler_id || "test-handler-#{System.unique_integer()}"

    :telemetry.attach_many(
      handler_id,
      PrismaticCompliance.Telemetry.events(),
      fn event, measurements, metadata, _config ->
        send(test_pid, {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    # Return handler_id for cleanup
    handler_id
  end

  @doc """
  Detaches a telemetry handler.
  """
  def detach_telemetry_handler(handler_id) do
    :telemetry.detach(handler_id)
  end

  @doc """
  Asserts that a telemetry event was received.

  ## Usage

      assert_telemetry_event([:compliance, :framework, :evaluated])

  """
  defmacro assert_telemetry_event(event, timeout \\ 1000) do
    quote do
      assert_receive {:telemetry_event, unquote(event), _measurements, _metadata}, unquote(timeout)
    end
  end

  @doc """
  Asserts that a telemetry event was received with specific measurements.
  """
  defmacro assert_telemetry_event_with(event, measurements_matcher, timeout \\ 1000) do
    quote do
      assert_receive {:telemetry_event, unquote(event), measurements, _metadata}, unquote(timeout)
      assert match?(unquote(measurements_matcher), measurements)
    end
  end
end
