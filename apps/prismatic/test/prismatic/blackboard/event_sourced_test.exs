defmodule Prismatic.Blackboard.EventSourcedTest do
  @moduledoc """
  Tests for the event-sourced `Prismatic.Blackboard` facade running against
  the in-memory ETS store. The Ecto store has its own integration test that
  requires the Postgres sandbox.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.{ConflictDetector, Entry, Event, Projector, Store}

  setup do
    previous = Application.get_env(:prismatic, :blackboard_store)
    Application.put_env(:prismatic, :blackboard_store, Store.ETS)
    Store.ETS.reset!()

    on_exit(fn ->
      if previous do
        Application.put_env(:prismatic, :blackboard_store, previous)
      else
        Application.delete_env(:prismatic, :blackboard_store)
      end

      Store.ETS.reset!()
    end)

    :ok
  end

  describe "create_board/2" do
    test "creates a board and emits :board_created event" do
      assert {:ok, board} =
               Blackboard.create_board(%{name: "DD case 1", workspace: :dd})

      assert board.name == "DD case 1"
      assert board.workspace == :dd
      assert board.status == :open
      assert board.last_event_sequence == 1

      assert {:ok, [%Event{type: :board_created} = ev], _meta} =
               Blackboard.list_events(board.id)

      assert ev.sequence == 1
    end

    test "returns error on missing name" do
      assert {:error, _} = Blackboard.create_board(%{workspace: :dd})
    end
  end

  describe "append_entry/3" do
    setup do
      {:ok, board} = Blackboard.create_board(%{name: "Test board"})
      %{board: board}
    end

    test "appends a typed entry and writes :entry_appended event", %{board: board} do
      assert {:ok, entry} =
               Blackboard.append_entry(board.id, %{
                 type: :claim,
                 body: %{"statement" => "subject is solvent"}
               })

      assert entry.type == :claim
      assert entry.status == :open
      assert is_binary(entry.id)

      assert {:ok, events, _meta} = Blackboard.list_events(board.id)
      assert Enum.any?(events, &(&1.type == :entry_appended))
    end

    test "rejects invalid entry type", %{board: board} do
      assert {:error, :invalid_type} =
               Blackboard.append_entry(board.id, %{type: :bogus, body: %{}})
    end

    test "rejects invalid body for typed entry", %{board: board} do
      assert {:error, {:invalid_body, errors}} =
               Blackboard.append_entry(board.id, %{type: :claim, body: %{}})

      assert Enum.any?(errors, &String.contains?(&1, "statement"))
    end

    test "is idempotent on idempotency_key", %{board: board} do
      attrs = %{type: :hypothesis, body: %{"statement" => "h1"}}

      assert {:ok, entry1} =
               Blackboard.append_entry(board.id, attrs, idempotency_key: "abc")

      assert {:ok, entry2} =
               Blackboard.append_entry(board.id, attrs, idempotency_key: "abc")

      assert entry1.id == entry2.id
    end

    test "stale_sequence error when expected_sequence does not match", %{board: board} do
      assert {:error, :stale_sequence} =
               Blackboard.append_entry(
                 board.id,
                 %{type: :human_note, body: %{"text" => "x"}},
                 expected_sequence: 99
               )
    end
  end

  describe "resolve_entry/4" do
    setup do
      {:ok, board} = Blackboard.create_board(%{name: "B"})

      {:ok, entry} =
        Blackboard.append_entry(board.id, %{
          type: :hypothesis,
          body: %{"statement" => "stub"}
        })

      %{board: board, entry: entry}
    end

    test "transitions open → resolved", %{board: board, entry: entry} do
      assert {:ok, resolved} =
               Blackboard.resolve_entry(board.id, entry.id, %{
                 status: "resolved",
                 reason: "manual"
               })

      assert resolved.status == :resolved
      assert resolved.resolved_at
    end

    test "rejects double resolve", %{board: board, entry: entry} do
      {:ok, _} =
        Blackboard.resolve_entry(board.id, entry.id, %{status: "resolved", reason: "ok"})

      assert {:error, :invalid_status_transition} =
               Blackboard.resolve_entry(board.id, entry.id, %{status: "rejected", reason: "x"})
    end
  end

  describe "list_entries/3 filtering" do
    setup do
      {:ok, board} = Blackboard.create_board(%{name: "Filter test"})

      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "c1"}})

      Blackboard.append_entry(board.id, %{
        type: :evidence,
        body: %{"summary" => "e1", "direction" => "supports"}
      })

      Blackboard.append_entry(board.id, %{type: :hypothesis, body: %{"statement" => "h1"}})

      %{board: board}
    end

    test "filters by type", %{board: board} do
      assert {:ok, [entry], _meta} =
               Blackboard.list_entries(board.id, %{type: :evidence})

      assert entry.type == :evidence
    end

    test "returns all when no filter", %{board: board} do
      assert {:ok, entries, _meta} = Blackboard.list_entries(board.id)
      assert length(entries) == 3
    end
  end

  describe "snapshot/1" do
    test "creates a snapshot reflecting current state" do
      {:ok, board} = Blackboard.create_board(%{name: "Snap"})

      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "x"}})
      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "y"}})

      assert {:ok, snapshot} = Blackboard.snapshot(board.id)
      assert snapshot.sequence >= 3
      assert Map.get(snapshot.entry_counts, "claim") == 2
    end
  end

  describe "replay/1" do
    test "deterministic projection equals snapshot state shape" do
      {:ok, board} = Blackboard.create_board(%{name: "Replay"})

      Blackboard.append_entry(board.id, %{
        type: :evidence,
        body: %{"summary" => "x", "direction" => "supports"}
      })

      Blackboard.append_entry(board.id, %{type: :claim, body: %{"statement" => "x"}})

      assert {:ok, projection} = Blackboard.replay(board.id)
      assert projection.sequence >= 3
      assert is_float(projection.health_score)
    end
  end

  describe "ConflictDetector" do
    test "detects duplicate task titles" do
      {:ok, board} = Blackboard.create_board(%{name: "Conflict-tasks"})

      {:ok, _t1} =
        Blackboard.append_entry(board.id, %{type: :task, body: %{"title" => "review legal"}})

      {:ok, _t2} =
        Blackboard.append_entry(board.id, %{type: :task, body: %{"title" => "Review Legal"}})

      {:ok, [%Entry{} = e1, %Entry{} = e2 | _], _meta} =
        Blackboard.list_entries(board.id, %{type: :task})

      detections = ConflictDetector.scan([e1, e2])
      assert Enum.any?(detections, &(&1.kind == :duplicate_task))
    end

    test "Projector reduces events deterministically" do
      events = [
        %Event{
          id: Ecto.UUID.generate(),
          board_id: "b",
          type: :board_created,
          payload: %{},
          actor: %{},
          sequence: 1,
          inserted_at: DateTime.utc_now()
        },
        %Event{
          id: Ecto.UUID.generate(),
          board_id: "b",
          type: :entry_appended,
          payload: %{"entry_type" => "claim"},
          actor: %{},
          sequence: 2,
          inserted_at: DateTime.utc_now()
        }
      ]

      projection = Projector.project(events)
      assert projection.sequence == 2
      assert Map.get(projection.entry_counts, :claim) == 1
    end
  end

  describe "attach_to_case/3" do
    test "associates a case_id with an existing board" do
      {:ok, board} = Blackboard.create_board(%{name: "no-case"})
      assert is_nil(board.case_id)

      assert {:ok, attached} = Blackboard.attach_to_case(board.id, "2026-05-06-acme")
      assert attached.case_id == "2026-05-06-acme"
    end
  end

  describe "ensure_board_for_case/2" do
    test "creates a new board when none exists for a case" do
      assert {:ok, board} = Blackboard.ensure_board_for_case("2026-05-06-newcase")
      assert board.case_id == "2026-05-06-newcase"
      assert board.workspace == :dd
    end

    test "returns existing board when already attached" do
      {:ok, first} = Blackboard.ensure_board_for_case("2026-05-06-existing")
      {:ok, second} = Blackboard.ensure_board_for_case("2026-05-06-existing")
      assert first.id == second.id
    end
  end

  describe "policy" do
    test "guest is blocked from append_entry" do
      {:ok, board} = Blackboard.create_board(%{name: "Policy test"})

      actor = %{kind: :human, role: :guest}

      assert {:error, :unauthorized} =
               Blackboard.append_entry(
                 board.id,
                 %{type: :human_note, body: %{"text" => "denied"}},
                 actor: actor
               )
    end

    test "viewer cannot create boards" do
      actor = %{kind: :human, role: :viewer}

      assert {:error, :unauthorized} =
               Blackboard.create_board(%{name: "viewer-board"}, actor: actor)
    end

    test "analyst can append entries" do
      {:ok, board} = Blackboard.create_board(%{name: "Policy test 2"})
      actor = %{kind: :human, role: :analyst}

      assert {:ok, _entry} =
               Blackboard.append_entry(
                 board.id,
                 %{type: :human_note, body: %{"text" => "ok"}},
                 actor: actor
               )
    end
  end
end
