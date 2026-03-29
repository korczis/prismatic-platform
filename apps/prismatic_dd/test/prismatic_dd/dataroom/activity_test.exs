defmodule PrismaticDd.Dataroom.ActivityTest do
  @moduledoc """
  Tests for DD Dataroom activity event schema.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.DdActivityEvent

  describe "DdActivityEvent schema" do
    test "event_types/0 returns comprehensive list" do
      types = DdActivityEvent.event_types()
      assert is_list(types)
      assert length(types) > 10

      # Key events must be present
      assert "deal_created" in types
      assert "document_registered" in types
      assert "question_received" in types
      assert "draft_approved" in types
      assert "draft_rejected" in types
      assert "system_alert" in types
    end

    test "entity_types/0 returns expected types" do
      types = DdActivityEvent.entity_types()
      assert "deal" in types
      assert "document" in types
      assert "question" in types
      assert "answer_draft" in types
      assert "system" in types
    end

    test "changeset validates required fields" do
      changeset = DdActivityEvent.changeset(%DdActivityEvent{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert errors[:event_type]
      assert errors[:entity_type]
      assert errors[:deal_id]
    end

    test "changeset validates event_type inclusion" do
      changeset =
        DdActivityEvent.changeset(%DdActivityEvent{}, %{
          event_type: "invalid_event",
          entity_type: "deal",
          deal_id: Ecto.UUID.generate()
        })

      assert %{event_type: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates entity_type inclusion" do
      changeset =
        DdActivityEvent.changeset(%DdActivityEvent{}, %{
          event_type: "deal_created",
          entity_type: "invalid_type",
          deal_id: Ecto.UUID.generate()
        })

      assert %{entity_type: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset accepts valid event" do
      changeset =
        DdActivityEvent.changeset(%DdActivityEvent{}, %{
          event_type: "document_registered",
          entity_type: "document",
          deal_id: Ecto.UUID.generate(),
          entity_id: Ecto.UUID.generate(),
          actor: "korczis",
          details: %{"title" => "Articles of Association"}
        })

      assert changeset.valid?
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
