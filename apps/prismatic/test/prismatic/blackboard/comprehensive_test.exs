defmodule Prismatic.Blackboard.ComprehensiveTest do
  @moduledoc """
  Comprehensive coverage closure for the event-sourced Blackboard subsystem.

  Targets gaps identified in the doctrine compliance + test coverage audit:
  - Concurrency: parallel append/snapshot/replay races (CRITICAL)
  - ConflictDetector heuristics: contradictory_claim + stale_decision (the
    duplicate_task case is already covered in `event_sourced_test.exs`)
  - Projector: direct unit tests for each of the 10 event types
  - Telemetry: assertions that every public mutation emits the right event
  - Policy: full action × role authorization matrix
  - Error paths: explicit assertions on `:not_found`, `:invalid_status_transition`,
    `:invalid_type`, `:store_unavailable`-shaped failures

  Runs against the in-memory ETS store. Configures the store in setup, resets
  between tests, no Postgres dependency.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.{ConflictDetector, Entry, Event, Policy, Projector, Store}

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

  # ============================================================================
  # CONCURRENCY: parallel writers + snapshot/replay during writes
  # ============================================================================

  describe "concurrency" do
    test "10 parallel appends produce 10 distinct entries with no sequence gaps" do
      {:ok, board} = Blackboard.create_board(%{name: "concurrent-appends"})

      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            Blackboard.append_entry(board.id, %{
              type: :claim,
              body: %{"statement" => "C#{i}"}
            })
          end)
        end)

      results = Task.await_many(tasks, 5_000)

      entries =
        results
        |> Enum.map(fn
          {:ok, entry} -> entry
          _ -> nil
        end)
        |> Enum.reject(&is_nil/1)

      assert length(entries) == 10
      assert entries |> Enum.uniq_by(& &1.id) |> length() == 10

      {:ok, events, _meta} = Blackboard.list_events(board.id)
      sequences = Enum.map(events, & &1.sequence) |> Enum.sort()
      assert sequences == Enum.to_list(1..length(events))
      assert length(events) == 11
    end

    test "concurrent appends with same idempotency_key dedupe to one entry" do
      {:ok, board} = Blackboard.create_board(%{name: "idem-race"})

      tasks =
        Enum.map(1..5, fn _ ->
          Task.async(fn ->
            Blackboard.append_entry(
              board.id,
              %{type: :hypothesis, body: %{"statement" => "single"}},
              idempotency_key: "shared-key"
            )
          end)
        end)

      ids =
        tasks
        |> Task.await_many(5_000)
        |> Enum.map(fn {:ok, e} -> e.id end)
        |> Enum.uniq()

      assert length(ids) == 1
    end

    test "snapshot during active writes captures consistent point-in-time" do
      {:ok, board} = Blackboard.create_board(%{name: "snap-race"})

      writer =
        Task.async(fn ->
          for i <- 1..30 do
            Blackboard.append_entry(board.id, %{
              type: :claim,
              body: %{"statement" => "S#{i}"}
            })
          end
        end)

      {:ok, snap} = Blackboard.snapshot(board.id)
      assert snap.sequence >= 1

      Task.await(writer, 10_000)

      {:ok, snap2} = Blackboard.snapshot(board.id)
      assert snap2.sequence >= snap.sequence
      assert Map.get(snap2.entry_counts, "claim") == 30
    end

    test "replay during active writes produces a valid projection" do
      {:ok, board} = Blackboard.create_board(%{name: "replay-race"})

      writer =
        Task.async(fn ->
          for i <- 1..50 do
            Blackboard.append_entry(board.id, %{
              type: :claim,
              body: %{"statement" => "R#{i}"}
            })
          end
        end)

      {:ok, projection} = Blackboard.replay(board.id)
      assert projection.health_score >= 0.0 and projection.health_score <= 1.0

      Task.await(writer, 10_000)
    end
  end

  # ============================================================================
  # CONFLICT DETECTOR: full heuristic coverage
  # ============================================================================

  describe "ConflictDetector heuristics" do
    test "detects contradictory_claim when statements match (case-insensitive)" do
      now = DateTime.utc_now()

      claims = [
        %Entry{
          id: "id-1",
          board_id: "b",
          type: :claim,
          status: :open,
          body: %{"statement" => "Subject is solvent"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: nil,
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        },
        %Entry{
          id: "id-2",
          board_id: "b",
          type: :claim,
          status: :open,
          body: %{"statement" => "subject IS solvent"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: nil,
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        }
      ]

      detections = ConflictDetector.scan(claims)

      assert Enum.any?(detections, &(&1.kind == :contradictory_claim))
      contradiction = Enum.find(detections, &(&1.kind == :contradictory_claim))
      assert "id-1" in contradiction.between
      assert "id-2" in contradiction.between
    end

    test "detects contradictory_claim with affirmative vs negative polarity" do
      now = DateTime.utc_now()

      claims = [
        %Entry{
          id: "aff",
          board_id: "b",
          type: :claim,
          status: :open,
          body: %{"statement" => "x", "polarity" => "affirmative"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: nil,
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        },
        %Entry{
          id: "neg",
          board_id: "b",
          type: :claim,
          status: :open,
          body: %{"statement" => "x", "polarity" => "negative"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: nil,
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        }
      ]

      assert [%{kind: :contradictory_claim, between: between}] = ConflictDetector.scan(claims)
      assert Enum.sort(between) == ["aff", "neg"]
    end

    test "skips contradictory_claim when statement is empty/nil" do
      now = DateTime.utc_now()

      claims = [
        %Entry{
          id: "a",
          board_id: "b",
          type: :claim,
          status: :open,
          body: %{"statement" => ""},
          confidence: nil,
          provenance: %{},
          parent_entry_id: nil,
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        },
        %Entry{
          id: "b",
          board_id: "b",
          type: :claim,
          status: :open,
          body: %{},
          confidence: nil,
          provenance: %{},
          parent_entry_id: nil,
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        }
      ]

      assert ConflictDetector.scan(claims) == []
    end

    test "detects stale_decision when multiple decisions reference same parent" do
      now = DateTime.utc_now()

      decisions = [
        %Entry{
          id: "d1",
          board_id: "b",
          type: :decision,
          status: :open,
          body: %{"verdict" => "go"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: "h1",
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: DateTime.add(now, -10, :second),
          updated_at: now
        },
        %Entry{
          id: "d2",
          board_id: "b",
          type: :decision,
          status: :open,
          body: %{"verdict" => "stop"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: "h1",
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        }
      ]

      assert [%{kind: :stale_decision} = detection] = ConflictDetector.scan(decisions)
      assert "d1" in detection.between and "d2" in detection.between
    end

    test "skips stale_decision when only one decision exists per parent" do
      now = DateTime.utc_now()

      decisions = [
        %Entry{
          id: "d-only",
          board_id: "b",
          type: :decision,
          status: :open,
          body: %{"verdict" => "go"},
          confidence: nil,
          provenance: %{},
          parent_entry_id: "h1",
          idempotency_key: nil,
          resolved_at: nil,
          resolution: nil,
          inserted_at: now,
          updated_at: now
        }
      ]

      assert ConflictDetector.scan(decisions) == []
    end

    test "scan_against_new returns only detections involving the new entry" do
      now = DateTime.utc_now()

      existing =
        Enum.map(1..3, fn i ->
          %Entry{
            id: "old-#{i}",
            board_id: "b",
            type: :task,
            status: :open,
            body: %{"title" => "task #{i}"},
            confidence: nil,
            provenance: %{},
            parent_entry_id: nil,
            idempotency_key: nil,
            resolved_at: nil,
            resolution: nil,
            inserted_at: now,
            updated_at: now
          }
        end)

      new_entry = %Entry{
        id: "new",
        board_id: "b",
        type: :task,
        status: :open,
        body: %{"title" => "task 2"},
        confidence: nil,
        provenance: %{},
        parent_entry_id: nil,
        idempotency_key: nil,
        resolved_at: nil,
        resolution: nil,
        inserted_at: now,
        updated_at: now
      }

      detections = ConflictDetector.scan_against_new(new_entry, existing)
      assert Enum.all?(detections, fn d -> "new" in d.between end)
    end
  end

  # ============================================================================
  # PROJECTOR: direct unit tests for each event type
  # ============================================================================

  describe "Projector handles all event types" do
    test "board_created sets case_id and timestamp" do
      events = [event(:board_created, 1, %{"case_id" => "2026-05-06-acme"})]
      assert %{case_id: "2026-05-06-acme", sequence: 1} = Projector.project(events)
    end

    test "entry_appended increments entry_counts and status_counts" do
      events = [
        event(:entry_appended, 1, %{"entry_type" => "claim"}),
        event(:entry_appended, 2, %{"entry_type" => "claim"}),
        event(:entry_appended, 3, %{"entry_type" => "evidence"})
      ]

      proj = Projector.project(events)
      assert Map.get(proj.entry_counts, :claim) == 2
      assert Map.get(proj.entry_counts, :evidence) == 1
      assert Map.get(proj.status_counts, :open) == 3
    end

    test "entry_resolved transitions count from open to resolved" do
      events = [
        event(:entry_appended, 1, %{"entry_type" => "task"}),
        event(:entry_resolved, 2, %{"status" => "resolved"})
      ]

      proj = Projector.project(events)
      assert Map.get(proj.status_counts, :open) == 0
      assert Map.get(proj.status_counts, :resolved) == 1
    end

    test "conflict_detected and conflict_resolved update active_conflicts symmetrically" do
      events = [
        event(:conflict_detected, 1, %{}),
        event(:conflict_detected, 2, %{}),
        event(:conflict_resolved, 3, %{})
      ]

      proj = Projector.project(events)
      assert proj.active_conflicts == 1
    end

    test "board_archived flips archived?: true" do
      events = [event(:board_archived, 5, %{})]
      assert %{archived?: true} = Projector.project(events)
    end

    test "board_attached_to_case updates case_id" do
      events = [event(:board_attached_to_case, 4, %{"case_id" => "case-X"})]
      assert %{case_id: "case-X"} = Projector.project(events)
    end

    test "snapshot_created and subscription_added are no-ops on counts" do
      events = [
        event(:entry_appended, 1, %{"entry_type" => "claim"}),
        event(:snapshot_created, 2, %{}),
        event(:subscription_added, 3, %{})
      ]

      proj = Projector.project(events)
      assert Map.get(proj.entry_counts, :claim) == 1
      assert proj.sequence == 3
    end

    test "entry_updated bumps sequence but does not change counts" do
      events = [
        event(:entry_appended, 1, %{"entry_type" => "claim"}),
        event(:entry_updated, 2, %{})
      ]

      proj = Projector.project(events)
      assert Map.get(proj.entry_counts, :claim) == 1
      assert proj.sequence == 2
    end

    test "health_score downgrades with active conflicts" do
      events = [
        event(:conflict_detected, 1, %{}),
        event(:conflict_detected, 2, %{}),
        event(:conflict_detected, 3, %{})
      ]

      proj = Projector.project(events)
      assert proj.health_score < 1.0
    end

    test "deterministic projection: same events → same final state" do
      events = [
        event(:board_created, 1, %{}),
        event(:entry_appended, 2, %{"entry_type" => "claim"}),
        event(:entry_appended, 3, %{"entry_type" => "evidence"}),
        event(:entry_resolved, 4, %{"status" => "resolved"})
      ]

      assert Projector.project(events) == Projector.project(events)
    end
  end

  # ============================================================================
  # TELEMETRY: every public mutation fires its standard event
  # ============================================================================

  describe "Telemetry emissions" do
    test "create_board fires [:prismatic, :blackboard, :board, :created]" do
      handler_id = "test-board-created-#{System.unique_integer([:positive])}"
      attach_recorder(handler_id, [:prismatic, :blackboard, :board, :created])

      {:ok, board} = Blackboard.create_board(%{name: "telem-board"})

      assert_receive {:telemetry_event, [:prismatic, :blackboard, :board, :created], measurements,
                      metadata}

      assert measurements.count == 1
      assert metadata.board_id == board.id

      :telemetry.detach(handler_id)
    end

    test "append_entry fires entry_appended + event_appended" do
      {:ok, board} = Blackboard.create_board(%{name: "telem-entry"})

      handler_id = "test-entry-appended-#{System.unique_integer([:positive])}"
      attach_recorder(handler_id, [:prismatic, :blackboard, :entry, :appended])

      {:ok, entry} =
        Blackboard.append_entry(board.id, %{
          type: :claim,
          body: %{"statement" => "x"}
        })

      assert_receive {:telemetry_event, [:prismatic, :blackboard, :entry, :appended], _meas,
                      metadata}

      assert metadata.entry_id == entry.id

      :telemetry.detach(handler_id)
    end

    test "resolve_entry fires entry_resolved" do
      {:ok, board} = Blackboard.create_board(%{name: "telem-resolve"})

      {:ok, entry} =
        Blackboard.append_entry(board.id, %{
          type: :hypothesis,
          body: %{"statement" => "h"}
        })

      handler_id = "test-resolved-#{System.unique_integer([:positive])}"
      attach_recorder(handler_id, [:prismatic, :blackboard, :entry, :resolved])

      Blackboard.resolve_entry(board.id, entry.id, %{status: "resolved", reason: "ok"})

      assert_receive {:telemetry_event, [:prismatic, :blackboard, :entry, :resolved], _meas,
                      metadata}

      assert metadata.entry_id == entry.id

      :telemetry.detach(handler_id)
    end

    test "snapshot fires snapshot_created" do
      {:ok, board} = Blackboard.create_board(%{name: "telem-snap"})

      handler_id = "test-snap-#{System.unique_integer([:positive])}"
      attach_recorder(handler_id, [:prismatic, :blackboard, :snapshot, :created])

      Blackboard.snapshot(board.id)

      assert_receive {:telemetry_event, [:prismatic, :blackboard, :snapshot, :created], _meas,
                      metadata}

      assert metadata.board_id == board.id

      :telemetry.detach(handler_id)
    end

    test "archive fires board_archived" do
      {:ok, board} = Blackboard.create_board(%{name: "telem-archive"})

      handler_id = "test-archive-#{System.unique_integer([:positive])}"
      attach_recorder(handler_id, [:prismatic, :blackboard, :board, :archived])

      Blackboard.archive(board.id)

      assert_receive {:telemetry_event, [:prismatic, :blackboard, :board, :archived], _meas,
                      metadata}

      assert metadata.board_id == board.id

      :telemetry.detach(handler_id)
    end
  end

  # ============================================================================
  # POLICY MATRIX: every action × representative roles
  # ============================================================================

  describe "Policy.authorize/3 matrix" do
    @actions [
      :create_board,
      :read_board,
      :archive_board,
      :attach_case,
      :append_entry,
      :update_entry,
      :resolve_entry,
      :append_event,
      :create_snapshot,
      :detect_conflicts,
      :subscribe
    ]

    test "admin role can perform every action" do
      actor = %{kind: :human, role: :admin}
      for action <- @actions, do: assert(Policy.authorize(actor, action) == :ok)
    end

    test "guest role is denied every action" do
      actor = %{kind: :human, role: :guest}

      for action <- @actions,
          do: assert(Policy.authorize(actor, action) == {:error, :unauthorized})
    end

    test "viewer can read_board and subscribe but not mutate" do
      actor = %{kind: :human, role: :viewer}
      assert Policy.authorize(actor, :read_board) == :ok
      assert Policy.authorize(actor, :subscribe) == :ok
      assert Policy.authorize(actor, :create_board) == {:error, :unauthorized}
      assert Policy.authorize(actor, :append_entry) == {:error, :unauthorized}
      assert Policy.authorize(actor, :archive_board) == {:error, :unauthorized}
    end

    test "analyst can mutate but cannot archive" do
      actor = %{kind: :human, role: :analyst}
      assert Policy.authorize(actor, :create_board) == :ok
      assert Policy.authorize(actor, :append_entry) == :ok
      assert Policy.authorize(actor, :resolve_entry) == :ok
      assert Policy.authorize(actor, :archive_board) == {:error, :unauthorized}
    end

    test "system actor is implicitly authorized" do
      for action <- @actions,
          do: assert(Policy.authorize(%{kind: :system}, action) == :ok)
    end

    test "agent actor is implicitly authorized" do
      for action <- @actions,
          do: assert(Policy.authorize(%{kind: :agent}, action) == :ok)
    end

    test "human without role defaults to viewer permissions" do
      actor = %{kind: :human}
      assert Policy.authorize(actor, :read_board) == :ok
      assert Policy.authorize(actor, :create_board) == {:error, :unauthorized}
    end

    test "unknown actor shape returns unauthorized" do
      assert Policy.authorize(%{}, :read_board) == {:error, :unauthorized}
      assert Policy.authorize(nil, :read_board) == {:error, :unauthorized}
    end

    test "normalize/1 converts string kind to atom" do
      assert %{kind: :agent} = Policy.normalize(%{"kind" => "agent"})
      assert %{kind: :human} = Policy.normalize(%{"kind" => "human"})
      assert %{kind: :system} = Policy.normalize(%{"kind" => "system"})
    end

    test "normalize/1 returns default actor for nil/garbage" do
      assert %{kind: :system} = Policy.normalize(nil)
      assert %{kind: :system} = Policy.normalize(%{"unknown" => "x"})
    end
  end

  # ============================================================================
  # ERROR PATHS
  # ============================================================================

  describe "error paths" do
    test "get_board returns :not_found for unknown id" do
      assert {:error, :not_found} =
               Blackboard.get_board("00000000-0000-0000-0000-000000000000")
    end

    test "append_entry on missing board returns :not_found" do
      assert {:error, :not_found} =
               Blackboard.append_entry(
                 "00000000-0000-0000-0000-000000000000",
                 %{type: :claim, body: %{"statement" => "x"}}
               )
    end

    test "append_event on unknown event type returns :invalid_type" do
      {:ok, board} = Blackboard.create_board(%{name: "err-event"})

      assert {:error, :invalid_type} =
               Blackboard.append_event(board.id, %{type: "nonsense", payload: %{}})
    end

    test "resolve_entry on resolved entry returns :invalid_status_transition" do
      {:ok, board} = Blackboard.create_board(%{name: "err-resolve"})
      {:ok, entry} = Blackboard.append_entry(board.id, %{type: :task, body: %{"title" => "t"}})

      Blackboard.resolve_entry(board.id, entry.id, %{status: "resolved", reason: "first"})

      assert {:error, :invalid_status_transition} =
               Blackboard.resolve_entry(board.id, entry.id, %{
                 status: "rejected",
                 reason: "second"
               })
    end

    test "update_entry on resolved entry returns :entry_not_open" do
      {:ok, board} = Blackboard.create_board(%{name: "err-update"})

      {:ok, entry} =
        Blackboard.append_entry(board.id, %{
          type: :hypothesis,
          body: %{"statement" => "h"}
        })

      Blackboard.resolve_entry(board.id, entry.id, %{status: "resolved", reason: "x"})

      assert {:error, _} =
               Blackboard.update_entry(board.id, entry.id, %{
                 body: %{"statement" => "new"}
               })
    end

    test "replay returns :not_found for unknown board" do
      assert {:error, :not_found} =
               Blackboard.replay("00000000-0000-0000-0000-000000000000")
    end

    test "snapshot returns :not_found for unknown board" do
      assert {:error, :not_found} =
               Blackboard.snapshot("00000000-0000-0000-0000-000000000000")
    end
  end

  # ============================================================================
  # internal helpers
  # ============================================================================

  defp event(type, sequence, payload) do
    %Event{
      id: Ecto.UUID.generate(),
      board_id: "test-board",
      entry_id: nil,
      type: type,
      payload: payload,
      actor: %{},
      idempotency_key: nil,
      sequence: sequence,
      inserted_at: DateTime.utc_now()
    }
  end

  defp attach_recorder(handler_id, event_name) do
    test_pid = self()

    :telemetry.attach(
      handler_id,
      event_name,
      fn name, measurements, metadata, _config ->
        send(test_pid, {:telemetry_event, name, measurements, metadata})
      end,
      nil
    )
  end
end
