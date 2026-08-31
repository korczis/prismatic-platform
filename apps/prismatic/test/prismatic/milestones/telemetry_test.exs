defmodule Prismatic.Milestones.TelemetryTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.Telemetry

  doctest Telemetry

  test "events/0 lists the span triplets and the projection op event" do
    events = Telemetry.events()
    assert [:prismatic, :milestones, :sync, :stop] in events
    assert [:prismatic, :milestones, :projection, :op] in events
    assert length(events) == 10
  end

  test "span/3 emits start and stop with merged metadata and returns the result" do
    parent = self()
    handler = "milestones-span-#{System.unique_integer([:positive])}"

    :telemetry.attach_many(
      handler,
      [
        [:prismatic, :milestones, :reconcile, :start],
        [:prismatic, :milestones, :reconcile, :stop]
      ],
      fn event, _measurements, metadata, _config -> send(parent, {event, metadata}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    assert :result == Telemetry.span(:reconcile, %{key: "k"}, fn -> {:result, %{issues: 3}} end)
    assert_receive {[:prismatic, :milestones, :reconcile, :start], %{key: "k"}}
    assert_receive {[:prismatic, :milestones, :reconcile, :stop], %{key: "k", issues: 3}}
  end

  test "projection_op/2 tags the operation" do
    parent = self()
    handler = "milestones-op-#{System.unique_integer([:positive])}"

    :telemetry.attach(
      handler,
      [:prismatic, :milestones, :projection, :op],
      fn _e, m, meta, _c -> send(parent, {m, meta}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler) end)

    assert :ok == Telemetry.projection_op(:create_issue, %{key: "k", issue: "a"})
    assert_receive {%{count: 1}, %{op: :create_issue, key: "k", issue: "a"}}
  end
end
