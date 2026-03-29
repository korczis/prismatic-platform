defmodule PrismaticDd.Schemas.DdActivityEventTest do
  @moduledoc """
  Tests for DdActivityEvent Ecto schema.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/schemas/dd_activity_event.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.DdActivityEvent

  describe "event_types/0" do
    test "returns comprehensive list" do
      types = DdActivityEvent.event_types()
      assert "deal_created" in types
      assert "draft_approved" in types
      assert length(types) > 10
    end
  end

  describe "changeset/2" do
    test "requires event_type, entity_type, deal_id" do
      changeset = DdActivityEvent.changeset(%DdActivityEvent{}, %{})
      refute changeset.valid?
    end

    test "validates event_type inclusion" do
      cs =
        DdActivityEvent.changeset(%DdActivityEvent{}, %{
          event_type: "bad",
          entity_type: "deal",
          deal_id: Ecto.UUID.generate()
        })

      refute cs.valid?
    end

    test "accepts valid event" do
      cs =
        DdActivityEvent.changeset(%DdActivityEvent{}, %{
          event_type: "deal_created",
          entity_type: "deal",
          deal_id: Ecto.UUID.generate()
        })

      assert cs.valid?
    end
  end
end
