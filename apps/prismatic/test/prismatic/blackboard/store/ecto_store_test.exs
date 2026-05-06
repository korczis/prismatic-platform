defmodule Prismatic.Blackboard.Store.EctoStoreTest do
  @moduledoc """
  Postgres-sandbox parity tests for `Prismatic.Blackboard.Store.Ecto`.

  Mirrors a subset of the scenarios in
  `apps/prismatic/test/prismatic/blackboard/event_sourced_test.exs` (which
  runs against the in-memory ETS store) so we have evidence the Ecto store
  obeys the same behaviour contract on real Postgres.

  Tests are tagged `@tag :integration` so they can be skipped in environments
  without a Postgres sandbox; the default `mix test` should pick them up.
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.Entry

  @moduletag :integration

  setup do
    # Default store impl is Ecto when :blackboard_store is unset.
    previous = Application.get_env(:prismatic, :blackboard_store)
    Application.delete_env(:prismatic, :blackboard_store)

    on_exit(fn ->
      if previous do
        Application.put_env(:prismatic, :blackboard_store, previous)
      end
    end)

    :ok
  end

  describe "Ecto store create_board + append_entry" do
    test "round-trips a board with a typed entry through Postgres" do
      assert {:ok, board} =
               Blackboard.create_board(%{name: "Ecto parity board", workspace: :dd})

      assert board.workspace == :dd
      assert board.last_event_sequence == 1

      assert {:ok, entry} =
               Blackboard.append_entry(board.id, %{
                 type: :claim,
                 body: %{"statement" => "subject is solvent"}
               })

      assert entry.type == :claim
      assert entry.status == :open

      # Events are persisted (not just in-memory).
      assert {:ok, events, _meta} = Blackboard.list_events(board.id)
      assert Enum.any?(events, &(&1.type == :board_created))
      assert Enum.any?(events, &(&1.type == :entry_appended))
    end
  end

  describe "Ecto store idempotency" do
    test "same idempotency_key returns same entry" do
      {:ok, board} = Blackboard.create_board(%{name: "Idem board"})

      attrs = %{type: :hypothesis, body: %{"statement" => "test"}}

      {:ok, e1} = Blackboard.append_entry(board.id, attrs, idempotency_key: "k1")
      {:ok, e2} = Blackboard.append_entry(board.id, attrs, idempotency_key: "k1")

      assert e1.id == e2.id
    end
  end

  describe "Ecto store filtering" do
    test "list_entries filters by type" do
      {:ok, board} = Blackboard.create_board(%{name: "Filter board"})

      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "c"}})

      Blackboard.append_entry(board.id, %{
        type: :evidence,
        body: %{"summary" => "e", "direction" => "supports"}
      })

      assert {:ok, [%Entry{type: :evidence}], _meta} =
               Blackboard.list_entries(board.id, %{type: :evidence})
    end
  end

  describe "Ecto store snapshot + replay" do
    test "snapshot reflects state and replay returns deterministic projection" do
      {:ok, board} = Blackboard.create_board(%{name: "Snap+replay"})

      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "x"}})
      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "y"}})

      assert {:ok, snapshot} = Blackboard.snapshot(board.id)
      assert snapshot.sequence >= 3
      assert Map.get(snapshot.entry_counts, "claim") == 2

      assert {:ok, projection} = Blackboard.replay(board.id)
      assert projection.sequence >= 3
      assert is_float(projection.health_score)
    end
  end

  describe "Ecto store status transitions" do
    test "rejects double-resolve" do
      {:ok, board} = Blackboard.create_board(%{name: "Resolve test"})

      {:ok, entry} =
        Blackboard.append_entry(board.id, %{
          type: :hypothesis,
          body: %{"statement" => "stub"}
        })

      {:ok, _} =
        Blackboard.resolve_entry(board.id, entry.id, %{
          status: "resolved",
          reason: "ok"
        })

      assert {:error, :invalid_status_transition} =
               Blackboard.resolve_entry(board.id, entry.id, %{
                 status: "rejected",
                 reason: "x"
               })
    end
  end

  describe "Ecto store case binding" do
    test "ensure_board_for_case + attach_to_case persist case_id" do
      assert {:ok, board} =
               Blackboard.ensure_board_for_case("2026-05-06-ecto-case")

      assert board.case_id == "2026-05-06-ecto-case"

      # Idempotent get-or-create.
      {:ok, board2} = Blackboard.ensure_board_for_case("2026-05-06-ecto-case")
      assert board2.id == board.id

      # attach_to_case rebinds.
      {:ok, board3} =
        Blackboard.attach_to_case(board.id, "2026-05-06-ecto-case-rebind")

      assert board3.case_id == "2026-05-06-ecto-case-rebind"
    end
  end
end
