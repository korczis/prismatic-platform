defmodule PrismaticConvergence.TelemetryTest do
  use ExUnit.Case, async: true

  describe "telemetry events" do
    test "pipeline lifecycle events are attached" do
      for event_suffix <- [:start, :stop, :exception] do
        event = [:prismatic_convergence, :pipeline, event_suffix]
        handlers = :telemetry.list_handlers(event)

        assert Enum.any?(handlers, fn handler ->
                 handler.id == "prismatic-convergence-telemetry"
               end),
               "Expected handler for #{inspect(event)}"
      end
    end

    test "stage-level events are attached" do
      for event_suffix <- [:start, :stop, :exception] do
        event = [:prismatic_convergence, :pipeline, :stage, event_suffix]
        handlers = :telemetry.list_handlers(event)

        assert Enum.any?(handlers, fn handler ->
                 handler.id == "prismatic-convergence-telemetry"
               end),
               "Expected handler for #{inspect(event)}"
      end
    end

    test "handle_event/4 returns :ok for pipeline events" do
      assert :ok =
               PrismaticConvergence.Telemetry.handle_event(
                 [:prismatic_convergence, :pipeline, :start],
                 %{system_time: System.system_time()},
                 %{pipeline_id: "test", domain: "example.com"},
                 %{}
               )
    end

    test "handle_event/4 returns :ok for stage events" do
      assert :ok =
               PrismaticConvergence.Telemetry.handle_event(
                 [:prismatic_convergence, :pipeline, :stage, :stop],
                 %{duration: 100},
                 %{pipeline_id: "test", domain: "example.com", stage: :discover},
                 %{}
               )
    end

    test "handle_event/4 returns :ok for exception events" do
      assert :ok =
               PrismaticConvergence.Telemetry.handle_event(
                 [:prismatic_convergence, :pipeline, :stage, :exception],
                 %{duration: 50},
                 %{
                   pipeline_id: "test",
                   domain: "example.com",
                   stage: :discover,
                   exception: "timeout"
                 },
                 %{}
               )
    end
  end
end
