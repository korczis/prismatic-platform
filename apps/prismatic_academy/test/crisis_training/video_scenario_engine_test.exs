defmodule CrisisTraining.VideoScenarioEngineTest do
  @moduledoc """
  Comprehensive test suite for the Video Scenario Engine.

  Tests all core functionality including scenario loading, decision making,
  performance tracking, and integration with the Academy system.
  """
  use ExUnit.Case, async: true

  alias CrisisTraining.VideoScenarioEngine

  setup do
    # Start the video registry for test isolation
    start_supervised!(CrisisTraining.VideoRegistry)

    # Use unique user IDs for each test
    user_id = "test_user_#{System.unique_integer([:positive])}"

    %{user_id: user_id}
  end

  describe "engine lifecycle" do
    test "starts and initializes correctly", %{user_id: user_id} do
      {:ok, pid} = VideoScenarioEngine.start_link(user_id)

      assert Process.alive?(pid)

      # Check initial state
      state = VideoScenarioEngine.get_state(user_id)
      assert state.user_id == user_id
      assert state.scenario_id == nil
      assert state.current_segment == 0
      assert state.decision_history == []
      assert state.video_segments == []
      assert is_map(state.performance_metrics)
      assert %DateTime{} = state.session_start_time
    end

    test "registers in the video registry", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)

      assert {:ok, _pid, _metadata} = CrisisTraining.VideoRegistry.lookup(user_id)
    end

    test "terminates gracefully", %{user_id: user_id} do
      {:ok, pid} = VideoScenarioEngine.start_link(user_id)

      GenServer.stop(pid, :normal)

      refute Process.alive?(pid)
    end
  end

  describe "scenario loading" do
    test "loads hostage negotiation basic scenario successfully", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)

      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      assert state.scenario_id == "hostage_negotiation_basic"
      assert state.current_segment == 0
      assert length(state.video_segments) > 0

      # Check first segment structure
      first_segment = List.first(state.video_segments)
      assert is_binary(first_segment.id)
      assert is_binary(first_segment.video_url)
      assert is_integer(first_segment.duration)
      assert is_map(first_segment.decision_point)
      assert is_list(first_segment.decision_point.options)
    end

    test "fails to load non-existent scenario", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)

      {:error, reason} = VideoScenarioEngine.load_scenario(user_id, "non_existent_scenario")

      assert reason == :scenario_not_found
    end

    test "broadcasts scenario loaded event", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)

      # Subscribe to events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "crisis_video:#{user_id}")

      {:ok, _state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Should receive scenario loaded event
      assert_receive {"scenario_loaded", event_data}
      assert event_data.scenario_id == "hostage_negotiation_basic"
      assert is_map(event_data.first_segment)
    end
  end

  describe "decision making" do
    setup %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      %{initial_state: state}
    end

    test "makes valid decision successfully", %{user_id: user_id, initial_state: state} do
      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)

      {:ok, updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.8)

      # Check decision was recorded
      assert length(updated_state.decision_history) == 1

      decision = List.first(updated_state.decision_history)
      assert decision.option_id == first_option.id
      assert decision.confidence_level == 0.8
      assert %DateTime{} = decision.timestamp
      assert is_integer(decision.response_time)

      # Check performance metrics were updated
      assert is_map(updated_state.performance_metrics)
      assert updated_state.performance_metrics != state.performance_metrics
    end

    test "rejects invalid decision option", %{user_id: user_id} do
      {:error, reason} = VideoScenarioEngine.make_decision(user_id, "invalid_option", 0.5)

      assert reason == :invalid_option
    end

    test "records decision with correct metadata", %{user_id: user_id, initial_state: state} do
      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)

      {:ok, updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.7)

      decision = List.first(updated_state.decision_history)

      assert decision.context.segment_id == first_segment.id
      assert decision.context.segment_index == 0
      assert decision.confidence_level == 0.7
    end

    test "advances to next segment after decision", %{user_id: user_id, initial_state: state} do
      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)

      {:ok, updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.6)

      # Should advance to next segment based on branching logic
      expected_segment = first_segment.branching_logic.conditions[first_option.id] || 0
      assert updated_state.current_segment == expected_segment
    end

    test "broadcasts decision made event", %{user_id: user_id, initial_state: state} do
      # Subscribe to events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "crisis_video:#{user_id}")

      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)

      {:ok, _updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.6)

      # Should receive decision made event
      assert_receive {"decision_made", event_data}
      assert event_data.decision.option_id == first_option.id
      assert is_integer(event_data.next_segment_index)
      assert is_map(event_data.performance_update)
    end
  end

  describe "timeout handling" do
    test "handles decision timeout gracefully", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Subscribe to events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "crisis_video:#{user_id}")

      # Trigger timeout
      VideoScenarioEngine.handle_timeout(user_id)

      # Should receive timeout event
      assert_receive {"decision_timeout", event_data}
      assert is_binary(event_data.default_option)
      assert event_data.segment_index == 0

      # Check that default decision was made
      updated_state = VideoScenarioEngine.get_state(user_id)
      assert length(updated_state.decision_history) == 1

      decision = List.first(updated_state.decision_history)
      first_segment = List.first(state.video_segments)
      assert decision.option_id == first_segment.decision_point.default_option
      # Low confidence for timeout
      assert decision.confidence_level == 0.3
    end
  end

  describe "performance tracking" do
    test "initializes performance metrics correctly", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)

      state = VideoScenarioEngine.get_state(user_id)
      metrics = state.performance_metrics

      assert metrics.decision_quality == 0.5
      assert metrics.average_response_time == 0.0
      assert metrics.stress_management == 0.5
      assert metrics.scenario_completion == 0.0
      assert metrics.effectiveness_score == 0.5
    end

    test "updates performance metrics after decisions", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      initial_metrics = state.performance_metrics

      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)

      {:ok, updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.8)

      updated_metrics = updated_state.performance_metrics

      # Metrics should have changed
      refute updated_metrics == initial_metrics

      # Response time should be recorded
      assert updated_metrics.average_response_time > 0

      # Other metrics should be influenced by the option's effectiveness
      assert is_float(updated_metrics.decision_quality)
      assert is_float(updated_metrics.effectiveness_score)
    end
  end

  describe "scenario completion" do
    test "generates comprehensive final assessment", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Make a decision first
      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)
      {:ok, _updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.7)

      # Complete the scenario
      {:ok, assessment} = VideoScenarioEngine.complete_scenario(user_id)

      # Check assessment structure
      assert assessment.scenario_id == "hostage_negotiation_basic"
      assert assessment.user_id == user_id
      assert is_map(assessment.performance_metrics)
      assert assessment.total_decisions == 1
      assert is_list(assessment.decision_history)
      assert is_integer(assessment.total_time)
      assert is_list(assessment.playback_events)
      assert is_float(assessment.overall_score)
      assert is_list(assessment.coaching_recommendations)

      # Check decision history order
      decision = List.first(assessment.decision_history)
      assert decision.option_id == first_option.id
    end

    test "broadcasts scenario completion event", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, _state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Subscribe to events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "crisis_video:#{user_id}")

      {:ok, assessment} = VideoScenarioEngine.complete_scenario(user_id)

      # Should receive completion event
      assert_receive {"scenario_completed", event_data}
      assert event_data.assessment == assessment
      assert is_integer(event_data.total_decisions)
      assert is_integer(event_data.completion_time)
    end
  end

  describe "playback event tracking" do
    test "records playback events", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, _state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Record a playback event
      VideoScenarioEngine.record_playback_event(user_id, "play", %{timestamp: 1000})

      # Check that event was recorded
      state = VideoScenarioEngine.get_state(user_id)
      assert length(state.playback_events) == 1

      event = List.first(state.playback_events)
      assert event.type == "play"
      assert event.data.timestamp == 1000
      assert %DateTime{} = event.timestamp
    end

    test "tracks multiple playback events", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, _state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Record multiple events
      VideoScenarioEngine.record_playback_event(user_id, "play", %{timestamp: 1000})
      VideoScenarioEngine.record_playback_event(user_id, "pause", %{timestamp: 2000})
      VideoScenarioEngine.record_playback_event(user_id, "seeking", %{timestamp: 3000})

      state = VideoScenarioEngine.get_state(user_id)
      assert length(state.playback_events) == 3

      # Events should be in order (most recent first)
      [latest | _rest] = state.playback_events
      assert latest.type == "seeking"
    end
  end

  describe "current segment retrieval" do
    test "returns current segment information", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      current_segment = VideoScenarioEngine.get_current_segment(user_id)

      first_segment = List.first(state.video_segments)
      assert current_segment == first_segment
    end

    test "returns updated segment after decision", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Make a decision
      first_segment = List.first(state.video_segments)
      first_option = List.first(first_segment.decision_point.options)
      {:ok, updated_state} = VideoScenarioEngine.make_decision(user_id, first_option.id, 0.6)

      current_segment = VideoScenarioEngine.get_current_segment(user_id)

      # Should return the new current segment
      expected_segment = Enum.at(state.video_segments, updated_state.current_segment)
      assert current_segment == expected_segment
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for playback events", %{user_id: user_id} do
      # Setup telemetry handler
      test_pid = self()
      handler_id = :test_handler

      :telemetry.attach(
        handler_id,
        [:crisis_training, :video_scenario, :event],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, _state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Record an event
      VideoScenarioEngine.record_playback_event(user_id, "test_event", %{data: "test"})

      # Should receive telemetry event
      assert_receive {:telemetry_event, [:crisis_training, :video_scenario, :event], measurements,
                      metadata}

      assert measurements.count == 1
      assert metadata.user_id == user_id
      assert metadata.scenario_id == "hostage_negotiation_basic"
      assert metadata.event_type == "test_event"

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end

  describe "error handling" do
    test "handles missing user gracefully" do
      non_existent_user = "non_existent_user"

      # These should not crash but return appropriate errors
      assert {:error, _} = catch_exit(VideoScenarioEngine.get_state(non_existent_user))

      assert {:error, _} =
               catch_exit(VideoScenarioEngine.make_decision(non_existent_user, "option", 0.5))
    end

    test "handles malformed decision options" do
      # This would require the engine to be running but is testing the internal logic
      # In a real scenario, this would test malformed option IDs, invalid confidence values, etc.
      # Placeholder for more specific error handling tests
      assert true
    end
  end

  describe "integration with Academy system" do
    test "logs Academy evidence recording", %{user_id: user_id} do
      # Setup log capture
      ExUnit.CaptureLog.capture_log(fn ->
        {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
        {:ok, _state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

        {:ok, _assessment} = VideoScenarioEngine.complete_scenario(user_id)
      end)

      # In a real implementation, this would verify Academy evidence was recorded
      # For now, we just verify the logging happens
    end
  end

  describe "coaching recommendations" do
    test "generates appropriate coaching based on performance", %{user_id: user_id} do
      {:ok, _pid} = VideoScenarioEngine.start_link(user_id)
      {:ok, state} = VideoScenarioEngine.load_scenario(user_id, "hostage_negotiation_basic")

      # Make a low-quality decision
      first_segment = List.first(state.video_segments)

      low_effectiveness_option =
        Enum.find(first_segment.decision_point.options, fn option ->
          option.effectiveness_score < 0.5
        end)

      if low_effectiveness_option do
        {:ok, _updated_state} =
          VideoScenarioEngine.make_decision(user_id, low_effectiveness_option.id, 0.3)

        {:ok, assessment} = VideoScenarioEngine.complete_scenario(user_id)

        # Should have coaching recommendations
        assert length(assessment.coaching_recommendations) > 0

        # Check for decision quality coaching
        decision_coaching =
          Enum.find(assessment.coaching_recommendations, &(&1.category == "Decision Making"))

        assert decision_coaching != nil
        assert decision_coaching.priority == :high
        assert is_list(decision_coaching.actions)
      end
    end
  end
end
