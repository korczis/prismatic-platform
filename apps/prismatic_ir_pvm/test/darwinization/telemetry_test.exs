defmodule Darwinization.TelemetryTest do
  use ExUnit.Case, async: true
  # doctest Darwinization.Telemetry

  alias Darwinization.{FitnessSample, Telemetry}

  # Capture telemetry events for testing
  def capture_events(event_names, fun) do
    pid = self()
    ref = make_ref()

    handler_id = "test_#{:erlang.system_time()}"

    # Attach a test handler that sends events to this process
    for event_name <- event_names do
      :telemetry.attach(
        "#{handler_id}_#{inspect(event_name)}",
        event_name,
        fn event, measurements, metadata, _config ->
          send(pid, {ref, event, measurements, metadata})
        end,
        %{}
      )
    end

    try do
      result = fun.()

      # Collect events
      events = collect_events(ref, event_names, [])
      {result, events}
    after
      # Clean up handlers
      for event_name <- event_names do
        :telemetry.detach("#{handler_id}_#{inspect(event_name)}")
      end
    end
  end

  defp collect_events(ref, event_names, acc, timeout \\ 100) do
    receive do
      {^ref, event, measurements, metadata} ->
        event_record = %{event: event, measurements: measurements, metadata: metadata}
        collect_events(ref, event_names, [event_record | acc], timeout)
    after
      timeout ->
        Enum.reverse(acc)
    end
  end

  describe "attach_default_handlers/0" do
    test "attaches all default handlers without error" do
      # First detach any existing handlers
      :ok = Telemetry.detach_default_handlers()

      # Attach default handlers
      assert :ok = Telemetry.attach_default_handlers()

      # Should be idempotent
      assert :ok = Telemetry.attach_default_handlers()
    end
  end

  describe "detach_default_handlers/0" do
    test "detaches all default handlers without error" do
      :ok = Telemetry.attach_default_handlers()
      assert :ok = Telemetry.detach_default_handlers()

      # Should be idempotent
      assert :ok = Telemetry.detach_default_handlers()
    end
  end

  describe "emit_selection_start/2" do
    test "emits selection start event with metadata" do
      event_names = [[:darwinization, :selection, :start]]

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_selection_start("email_investigation", %{context: "test"})
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :selection, :start]
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.task_type == "email_investigation"
      assert event.metadata.context == "test"
    end
  end

  describe "emit_selection_stop/4" do
    test "emits selection completion event with duration" do
      event_names = [[:darwinization, :selection, :stop]]

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_selection_stop(
          "email_investigation",
          "lin_123",
          125.5,
          %{fitness_score: 0.85, candidate_count: 3}
        )
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :selection, :stop]
      assert event.measurements.duration_ms == 125.5
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.task_type == "email_investigation"
      assert event.metadata.lineage_id == "lin_123"
      assert event.metadata.fitness_score == 0.85
      assert event.metadata.candidate_count == 3
    end
  end

  describe "emit_selection_fallback/3" do
    test "emits selection fallback event with reason" do
      event_names = [[:darwinization, :selection, :fallback]]

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_selection_fallback(
          "email_investigation",
          :no_active_lineages,
          %{attempted_count: 5}
        )
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :selection, :fallback]
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.task_type == "email_investigation"
      assert event.metadata.fallback_reason == :no_active_lineages
      assert event.metadata.attempted_count == 5
    end
  end

  describe "emit_outcome_recorded/2" do
    test "emits outcome recorded event with sample data" do
      event_names = [[:darwinization, :outcome, :recorded]]

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "email_investigation",
        success?: true,
        latency_ms: 1250.0,
        cost_units: 850,
        ir_lint_errors: 0,
        ir_lint_warnings: 2
      })

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_outcome_recorded(sample, 0.05)
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :outcome, :recorded]
      assert event.measurements.latency_ms == 1250.0
      assert event.measurements.cost_units == 850
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.lineage_id == "lin_123"
      assert event.metadata.task_type == "email_investigation"
      assert event.metadata.success? == true
      assert event.metadata.ir_lint_errors == 0
      assert event.metadata.ir_lint_warnings == 2
      assert event.metadata.fitness_delta == 0.05
    end

    test "handles nil optional fields in sample" do
      event_names = [[:darwinization, :outcome, :recorded]]

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: false,
        latency_ms: nil,
        cost_units: nil
      })

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_outcome_recorded(sample)
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.measurements.latency_ms == 0.0
      assert event.measurements.cost_units == 0
      assert event.metadata.success? == false
    end
  end

  describe "emit_fitness_updated/4" do
    test "emits fitness update event with score changes" do
      event_names = [[:darwinization, :fitness, :updated]]

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_fitness_updated("lin_123", "email_investigation", 0.80, 0.85)
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :fitness, :updated]
      assert event.measurements.fitness_score == 0.85
      assert event.measurements.fitness_delta == 0.05
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.lineage_id == "lin_123"
      assert event.metadata.task_type == "email_investigation"
    end
  end

  describe "emit_lineage_derived/4" do
    test "emits lineage derivation event" do
      event_names = [[:darwinization, :evolution, :derived]]

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_lineage_derived(
          "lin_parent",
          "lin_child",
          "performance_optimization",
          0.75
        )
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :evolution, :derived]
      assert event.measurements.initial_fitness_estimate == 0.75
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.parent_lineage_id == "lin_parent"
      assert event.metadata.child_lineage_id == "lin_child"
      assert event.metadata.derivation_reason == "performance_optimization"
    end
  end

  describe "emit_lineage_promoted/3" do
    test "emits lineage promotion event" do
      event_names = [[:darwinization, :evolution, :promoted]]

      {_result, events} = capture_events(event_names, fn ->
        Telemetry.emit_lineage_promoted("lin_123", "email_investigation", 0.88)
      end)

      assert length(events) == 1
      event = hd(events)

      assert event.event == [:darwinization, :evolution, :promoted]
      assert event.measurements.fitness_score == 0.88
      assert Map.has_key?(event.measurements, :timestamp)
      assert event.metadata.lineage_id == "lin_123"
      assert event.metadata.task_type == "email_investigation"
    end
  end

  describe "default event handlers" do
    test "selection completion handler logs appropriately" do
      # This tests the default handler function directly
      measurements = %{duration_ms: 125.5}
      metadata = %{
        task_type: "email_investigation",
        lineage_id: "lin_123",
        fitness_score: 0.85
      }

      # Should not raise errors
      assert :ok = Telemetry.handle_selection_event(
        [:darwinization, :selection, :stop],
        measurements,
        metadata,
        %{}
      )
    end

    test "fallback event handler logs warnings" do
      measurements = %{}
      metadata = %{
        task_type: "email_investigation",
        fallback_reason: :no_active_lineages
      }

      assert :ok = Telemetry.handle_fallback_event(
        [:darwinization, :selection, :fallback],
        measurements,
        metadata,
        %{}
      )
    end

    test "outcome event handler logs debug info" do
      measurements = %{latency_ms: 1250.0, cost_units: 850}
      metadata = %{
        lineage_id: "lin_123",
        success?: true,
        fitness_delta: 0.05
      }

      assert :ok = Telemetry.handle_outcome_event(
        [:darwinization, :outcome, :recorded],
        measurements,
        metadata,
        %{}
      )
    end

    test "fitness update handler logs debug info" do
      measurements = %{fitness_score: 0.85, fitness_delta: 0.05}
      metadata = %{lineage_id: "lin_123"}

      assert :ok = Telemetry.handle_fitness_event(
        [:darwinization, :fitness, :updated],
        measurements,
        metadata,
        %{}
      )
    end

    test "evolution event handler logs derivation info" do
      measurements = %{initial_fitness_estimate: 0.75}
      metadata = %{
        parent_lineage_id: "lin_parent",
        child_lineage_id: "lin_child",
        derivation_reason: "performance_optimization"
      }

      assert :ok = Telemetry.handle_evolution_event(
        [:darwinization, :evolution, :derived],
        measurements,
        metadata,
        %{}
      )
    end

    test "promotion event handler logs promotion info" do
      measurements = %{fitness_score: 0.88}
      metadata = %{
        lineage_id: "lin_123",
        task_type: "email_investigation"
      }

      assert :ok = Telemetry.handle_promotion_event(
        [:darwinization, :evolution, :promoted],
        measurements,
        metadata,
        %{}
      )
    end
  end

  describe "event flow integration" do
    test "complete selection flow emits start and stop events" do
      event_names = [
        [:darwinization, :selection, :start],
        [:darwinization, :selection, :stop]
      ]

      {_result, events} = capture_events(event_names, fn ->
        # Simulate selection flow
        Telemetry.emit_selection_start("email_investigation")
        :timer.sleep(10)  # Simulate processing time
        Telemetry.emit_selection_stop("email_investigation", "lin_123", 15.0)
      end)

      assert length(events) == 2

      start_event = Enum.find(events, &(&1.event == [:darwinization, :selection, :start]))
      stop_event = Enum.find(events, &(&1.event == [:darwinization, :selection, :stop]))

      assert start_event.metadata.task_type == "email_investigation"
      assert stop_event.metadata.task_type == "email_investigation"
      assert stop_event.metadata.lineage_id == "lin_123"
      assert stop_event.measurements.duration_ms == 15.0
    end

    test "outcome and fitness events are properly sequenced" do
      event_names = [
        [:darwinization, :outcome, :recorded],
        [:darwinization, :fitness, :updated]
      ]

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "test",
        success?: true,
        latency_ms: 1000.0
      })

      {_result, events} = capture_events(event_names, fn ->
        # Simulate outcome recording followed by fitness update
        Telemetry.emit_outcome_recorded(sample, 0.02)
        Telemetry.emit_fitness_updated("lin_123", "test", 0.80, 0.82)
      end)

      assert length(events) == 2

      outcome_event = Enum.find(events, &(&1.event == [:darwinization, :outcome, :recorded]))
      fitness_event = Enum.find(events, &(&1.event == [:darwinization, :fitness, :updated]))

      assert outcome_event.metadata.lineage_id == "lin_123"
      assert outcome_event.metadata.fitness_delta == 0.02
      assert fitness_event.metadata.lineage_id == "lin_123"
      assert fitness_event.measurements.fitness_delta == 0.02
    end
  end

  describe "error handling" do
    test "telemetry emissions handle missing metadata gracefully" do
      # Should not crash with minimal metadata
      assert :ok = Telemetry.emit_selection_start("test")
      assert :ok = Telemetry.emit_selection_stop("test", "lin_123", 10.0)
      assert :ok = Telemetry.emit_selection_fallback("test", :error)
    end

    test "default handlers handle malformed events gracefully" do
      # Test with incomplete metadata
      measurements = %{}
      metadata = %{}

      # Should not crash even with missing expected fields
      assert :ok = Telemetry.handle_selection_event(
        [:darwinization, :selection, :stop],
        measurements,
        metadata,
        %{}
      )

      assert :ok = Telemetry.handle_fallback_event(
        [:darwinization, :selection, :fallback],
        measurements,
        metadata,
        %{}
      )
    end
  end
end
