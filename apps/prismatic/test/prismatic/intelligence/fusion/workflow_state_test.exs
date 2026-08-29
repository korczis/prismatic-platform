defmodule Prismatic.Intelligence.Fusion.WorkflowStateTest do
  @moduledoc """
  Behavioural tests for `Prismatic.Intelligence.Fusion.WorkflowState`.

  The centrepiece is a regression test for the dropped-transition-metadata bug:
  `transition_to/3` used to file `transition_metadata` only into `state_history`,
  never merging it into `workflow_state.metadata`. That made the metadata argument
  of `SessionCoordinator.update_session_state/3` silently inert — callers wrote
  `%{active_tools: [...]}` and read back `%{}`. Reverting the
  `metadata: Map.merge(...)` line in `transition_to/3` must fail these tests.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Intelligence.Fusion.WorkflowState

  @moduletag :unit

  describe "transition_to/3 metadata merge (regression)" do
    test "transition metadata is readable off .metadata, not only state_history" do
      state =
        WorkflowState.new()
        |> WorkflowState.transition_to(:osint_collection, %{
          active_tools: ["email-intel", "domain-intel"],
          osint_params: %{depth: 2}
        })

      # The bug: these keys existed ONLY in state_history and were invisible here.
      assert state.metadata.active_tools == ["email-intel", "domain-intel"]
      assert state.metadata.osint_params == %{depth: 2}
    end

    test "merges into pre-existing metadata instead of replacing it" do
      state =
        WorkflowState.new(%{target: "test@example.com", user_id: "user123"})
        |> WorkflowState.transition_to(:osint_collection, %{active_tools: ["email-intel"]})

      assert state.metadata == %{
               target: "test@example.com",
               user_id: "user123",
               active_tools: ["email-intel"]
             }
    end

    test "later transition metadata wins on key collision" do
      state =
        WorkflowState.new(%{stage_note: "start"})
        |> WorkflowState.transition_to(:osint_collection, %{stage_note: "collecting"})
        |> WorkflowState.transition_to(:dd_processing, %{stage_note: "processing"})

      assert state.metadata.stage_note == "processing"
    end

    test "accumulates metadata across the whole workflow" do
      state =
        WorkflowState.new(%{target: "acme.cz"})
        |> WorkflowState.transition_to(:osint_collection, %{active_tools: ["whois"]})
        |> WorkflowState.transition_to(:dd_processing, %{dd_entity_id: "dd-1"})
        |> WorkflowState.transition_to(:academy_generation, %{case_id: "case-1"})
        |> WorkflowState.transition_to(:completed, %{})

      assert state.metadata == %{
               target: "acme.cz",
               active_tools: ["whois"],
               dd_entity_id: "dd-1",
               case_id: "case-1"
             }
    end

    test "records an error reason from a failing transition on the session metadata" do
      state =
        WorkflowState.new()
        |> WorkflowState.transition_to(:osint_collection, %{active_tools: ["whois"]})
        |> WorkflowState.transition_to(:error_recovery, %{error_reason: :timeout})

      assert state.metadata.error_reason == :timeout
      assert state.metadata.active_tools == ["whois"]
    end

    test "default (omitted) transition metadata leaves existing metadata untouched" do
      state =
        WorkflowState.new(%{target: "acme.cz"})
        |> WorkflowState.transition_to(:osint_collection)

      assert state.metadata == %{target: "acme.cz"}
    end
  end

  describe "transition_to/3 history, phase and progress" do
    test "prepends a history entry carrying phase, timestamp and its own metadata" do
      initial = WorkflowState.new()
      transition_metadata = %{active_tools: ["email-intel"]}

      state = WorkflowState.transition_to(initial, :osint_collection, transition_metadata)

      [newest | older] = state.state_history
      assert newest.phase == :osint_collection
      assert newest.metadata == transition_metadata
      assert %DateTime{} = newest.timestamp
      assert newest.timestamp.microsecond == {0, 0}
      assert older == initial.state_history
      assert length(state.state_history) == 2
    end

    test "sets the current phase and its progress" do
      state = WorkflowState.new() |> WorkflowState.transition_to(:osint_collection, %{})

      assert state.current_phase == :osint_collection
      assert state.progress == 0.25
    end

    test "leaves findings, entity, case, errors and retry count alone" do
      finding = %{tool_name: "whois", data: %{a: 1}, confidence: 0.9}

      before =
        WorkflowState.new()
        |> WorkflowState.add_osint_finding(finding)
        |> WorkflowState.set_dd_entity(%{id: "dd-1"})
        |> WorkflowState.increment_retry_count()

      after_transition = WorkflowState.transition_to(before, :dd_processing, %{note: "x"})

      assert after_transition.osint_findings == [finding]
      assert after_transition.dd_entity == %{id: "dd-1"}
      assert after_transition.academy_case == nil
      assert after_transition.errors == []
      assert after_transition.retry_count == 1
    end

    test "progress is derived from the target phase, for every phase" do
      expected = [
        {:initialized, 0.0},
        {:osint_collection, 0.25},
        {:dd_processing, 0.5},
        {:academy_generation, 0.75},
        {:completed, 1.0},
        {:failed, 0.0},
        {:error_recovery, 0.1}
      ]

      for {phase, progress} <- expected do
        state = WorkflowState.new() |> WorkflowState.transition_to(phase, %{})
        assert state.current_phase == phase
        assert state.progress == progress
      end
    end

    test "progress resets to 0.0 on failure even from a late phase" do
      state =
        WorkflowState.new()
        |> WorkflowState.transition_to(:academy_generation, %{})
        |> WorkflowState.transition_to(:failed, %{reason: "unrecoverable"})

      assert state.progress == 0.0
      assert state.metadata.reason == "unrecoverable"
    end
  end

  describe "new/0 and new/1" do
    test "new/0 starts initialized, at zero progress, with one history entry" do
      state = WorkflowState.new()

      assert state.current_phase == :initialized
      assert state.progress == 0.0
      assert state.osint_findings == []
      assert state.dd_entity == nil
      assert state.academy_case == nil
      assert state.errors == []
      assert state.retry_count == 0
      assert state.pending_events == []
      assert state.metadata == %{}

      assert [%{phase: :initialized, metadata: %{}, timestamp: timestamp}] = state.state_history
      assert timestamp.microsecond == {0, 0}
    end

    test "new/1 seeds .metadata but leaves the initial history entry's metadata empty" do
      state = WorkflowState.new(%{target: "test@example.com", user_id: "user123"})

      assert state.metadata == %{target: "test@example.com", user_id: "user123"}
      assert [%{phase: :initialized, metadata: %{}}] = state.state_history
      assert state.current_phase == :initialized
      assert state.progress == 0.0
    end

    test "new/1 replaces rather than merges the default empty metadata" do
      assert WorkflowState.new(%{}).metadata == %{}
    end
  end

  describe "update_metadata/2" do
    test "merges new keys into existing metadata" do
      state =
        WorkflowState.new(%{initial: "data"})
        |> WorkflowState.update_metadata(%{additional: "info", count: 42})

      assert state.metadata == %{initial: "data", additional: "info", count: 42}
    end

    test "new values win on key collision" do
      state =
        WorkflowState.new(%{count: 1})
        |> WorkflowState.update_metadata(%{count: 2})

      assert state.metadata == %{count: 2}
    end

    test "does not touch phase, progress or history" do
      before = WorkflowState.new() |> WorkflowState.transition_to(:dd_processing, %{})
      after_update = WorkflowState.update_metadata(before, %{note: "side channel"})

      assert after_update.current_phase == :dd_processing
      assert after_update.progress == 0.5
      assert after_update.state_history == before.state_history
    end
  end

  describe "accumulators" do
    test "add_osint_finding/2 prepends, newest first" do
      first = %{tool_name: "whois", data: %{}, confidence: 0.5}
      second = %{tool_name: "dns", data: %{}, confidence: 0.7}

      state =
        WorkflowState.new()
        |> WorkflowState.add_osint_finding(first)
        |> WorkflowState.add_osint_finding(second)

      assert state.osint_findings == [second, first]
    end

    test "add_error/4 stamps the phase the workflow was in when it failed" do
      state =
        WorkflowState.new()
        |> WorkflowState.transition_to(:osint_collection, %{})
        |> WorkflowState.add_error(:tool_timeout, "whois timed out", %{tool: "whois"})

      assert [error] = state.errors
      assert error.type == :tool_timeout
      assert error.message == "whois timed out"
      assert error.phase == :osint_collection
      assert error.metadata == %{tool: "whois"}
      assert error.timestamp.microsecond == {0, 0}
      # add_error does not itself change the phase
      assert state.current_phase == :osint_collection
    end

    test "retry count increments and resets" do
      state =
        WorkflowState.new()
        |> WorkflowState.increment_retry_count()
        |> WorkflowState.increment_retry_count()

      assert state.retry_count == 2
      assert WorkflowState.reset_retry_count(state).retry_count == 0
    end

    test "pending events queue newest-first and clear" do
      state =
        WorkflowState.new()
        |> WorkflowState.add_pending_event(%{type: :a})
        |> WorkflowState.add_pending_event(%{type: :b})

      assert state.pending_events == [%{type: :b}, %{type: :a}]
      assert WorkflowState.clear_pending_events(state).pending_events == []
    end
  end

  describe "phase predicates" do
    test "is_terminal_phase?/1 is true only for :completed and :failed" do
      for phase <- [:completed, :failed] do
        state = WorkflowState.new() |> WorkflowState.transition_to(phase, %{})
        assert WorkflowState.is_terminal_phase?(state)
      end

      non_terminal = [
        :initialized,
        :osint_collection,
        :dd_processing,
        :academy_generation,
        :error_recovery
      ]

      for phase <- non_terminal do
        state = WorkflowState.new() |> WorkflowState.transition_to(phase, %{})
        refute WorkflowState.is_terminal_phase?(state)
      end
    end

    test "is_error_phase?/1 is true only for :failed and :error_recovery" do
      for phase <- [:failed, :error_recovery] do
        state = WorkflowState.new() |> WorkflowState.transition_to(phase, %{})
        assert WorkflowState.is_error_phase?(state)
      end

      healthy = [
        :initialized,
        :osint_collection,
        :dd_processing,
        :academy_generation,
        :completed
      ]

      for phase <- healthy do
        state = WorkflowState.new() |> WorkflowState.transition_to(phase, %{})
        refute WorkflowState.is_error_phase?(state)
      end
    end
  end

  describe "get_summary_stats/1" do
    test "counts what the workflow has accumulated" do
      state =
        WorkflowState.new(%{target: "acme.cz"})
        |> WorkflowState.transition_to(:osint_collection, %{active_tools: ["whois"]})
        |> WorkflowState.add_osint_finding(%{tool_name: "whois", data: %{}, confidence: 0.8})
        |> WorkflowState.add_error(:soft, "retryable", %{})
        |> WorkflowState.increment_retry_count()
        |> WorkflowState.add_pending_event(%{type: :late})

      stats = WorkflowState.get_summary_stats(state)

      assert stats.current_phase == :osint_collection
      assert stats.progress == 0.25
      assert stats.osint_findings_count == 1
      assert stats.has_dd_entity == false
      assert stats.has_academy_case == false
      assert stats.error_count == 1
      assert stats.retry_count == 1
      assert stats.pending_events_count == 1
      assert stats.state_transitions_count == 2
      assert stats.is_terminal == false
      assert stats.is_error_state == false
      assert stats.total_duration_seconds >= 0
      assert stats.current_phase_duration_seconds >= 0
    end

    test "flags dd entity and academy case once set" do
      state =
        WorkflowState.new()
        |> WorkflowState.set_dd_entity(%{id: "dd-1"})
        |> WorkflowState.set_academy_case(%{case_id: "case-1"})
        |> WorkflowState.transition_to(:completed, %{})

      stats = WorkflowState.get_summary_stats(state)

      assert stats.has_dd_entity == true
      assert stats.has_academy_case == true
      assert stats.is_terminal == true
      assert stats.progress == 1.0
    end
  end

  describe "durations" do
    test "workflow duration measures from the oldest entry, phase duration from the newest" do
      old = DateTime.utc_now() |> DateTime.add(-120, :second) |> DateTime.truncate(:second)
      recent = DateTime.utc_now() |> DateTime.add(-10, :second) |> DateTime.truncate(:second)

      state = %{
        WorkflowState.new()
        | state_history: [
            %{phase: :osint_collection, timestamp: recent, metadata: %{}},
            %{phase: :initialized, timestamp: old, metadata: %{}}
          ]
      }

      assert WorkflowState.get_workflow_duration_seconds(state) >= 120
      phase_duration = WorkflowState.get_current_phase_duration_seconds(state)
      assert phase_duration >= 10
      assert phase_duration < 120
    end

    test "empty history yields zero durations" do
      state = %{WorkflowState.new() | state_history: []}

      assert WorkflowState.get_workflow_duration_seconds(state) == 0
      assert WorkflowState.get_current_phase_duration_seconds(state) == 0
    end
  end

  describe "to_map/1 and from_map/1" do
    test "round-trips a workflow state, metadata merge included" do
      state =
        WorkflowState.new(%{target: "acme.cz"})
        |> WorkflowState.transition_to(:osint_collection, %{active_tools: ["whois"]})

      map = WorkflowState.to_map(state)
      refute Map.has_key?(map, :__struct__)
      assert map.metadata == %{target: "acme.cz", active_tools: ["whois"]}

      assert {:ok, restored} = WorkflowState.from_map(map)
      assert restored == state
    end

    test "rejects an unknown phase" do
      map = WorkflowState.to_map(WorkflowState.new()) |> Map.put(:current_phase, :nonsense)

      assert {:error, {:invalid_field, :current_phase}} = WorkflowState.from_map(map)
    end

    test "rejects out-of-range progress" do
      map = WorkflowState.to_map(WorkflowState.new()) |> Map.put(:progress, 1.5)

      assert {:error, {:invalid_field, :progress}} = WorkflowState.from_map(map)
    end

    test "rejects an empty state history" do
      map = WorkflowState.to_map(WorkflowState.new()) |> Map.put(:state_history, [])

      assert {:error, {:invalid_field, :state_history}} = WorkflowState.from_map(map)
    end

    test "rejects a negative retry count" do
      map = WorkflowState.to_map(WorkflowState.new()) |> Map.put(:retry_count, -1)

      assert {:error, {:invalid_field, :retry_count}} = WorkflowState.from_map(map)
    end

    test "rejects an osint finding whose confidence is out of range" do
      bad = %{tool_name: "whois", data: %{}, confidence: 1.4}

      map =
        WorkflowState.to_map(WorkflowState.new())
        |> Map.put(:osint_findings, [bad])

      assert {:error, {:invalid_field, :osint_findings}} = WorkflowState.from_map(map)
    end
  end
end
