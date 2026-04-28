defmodule Prismatic.Investigations.Events.CaseEventTest do
  use ExUnit.Case, async: true

  alias Prismatic.Investigations.Events.CaseEvent

  test "module loaded" do
    assert Code.ensure_loaded?(CaseEvent)
  end

  test "schema source is case_events" do
    assert CaseEvent.__schema__(:source) == "case_events"
  end

  test "exposes domain conversion API" do
    assert function_exported?(CaseEvent, :changeset, 2)
    assert function_exported?(CaseEvent, :to_domain_event, 1)
    assert function_exported?(CaseEvent, :from_domain_event, 2)
  end
end
