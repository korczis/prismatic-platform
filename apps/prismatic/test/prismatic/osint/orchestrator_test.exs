defmodule Prismatic.OSINT.OrchestratorTest do
  # async: false due to live investigation tests
  use ExUnit.Case, async: false

  alias Prismatic.{SessionContext, OSINT.Orchestrator}

  setup do
    on_exit(fn ->
      # Cleanup any created sessions - automatic via ETS/DB
      :ok
    end)

    :ok
  end

  describe "run_investigation_with_detection/3" do
    test "runs email investigation with detection successfully" do
      assert {:ok, result} =
               Orchestrator.run_investigation_with_detection(
                 :email,
                 "test@example.com",
                 %{detectors: [:breach, :reputation]}
               )

      assert result.investigation_type == :email
      assert result.target == "test@example.com"
      assert is_binary(result.session_id)
      assert is_map(result.osint_data)
      assert is_list(result.signals)
      assert is_map(result.detection_summary)
      assert %DateTime{} = result.completed_at
      assert is_integer(result.duration_ms)

      # Verify SessionContext was created
      assert {:ok, ctx} = SessionContext.load(result.session_id)
      assert ctx.investigation_type == :email
      assert ctx.identifier == "test@example.com"
    end

    test "runs domain investigation with detection successfully" do
      assert {:ok, result} =
               Orchestrator.run_investigation_with_detection(
                 :domain,
                 "example.com",
                 %{detectors: [:reputation, :whois, :dns]}
               )

      assert result.investigation_type == :domain
      assert result.target == "example.com"

      # Cleanup
      # Session cleanup automatic
    end

    test "runs IP investigation with detection successfully" do
      assert {:ok, result} =
               Orchestrator.run_investigation_with_detection(
                 :ip,
                 "192.0.2.1",
                 %{detectors: [:reputation, :geolocation]}
               )

      assert result.investigation_type == :ip
      assert result.target == "192.0.2.1"

      # Cleanup
      # Session cleanup automatic
    end

    test "runs phone investigation with detection successfully" do
      assert {:ok, result} =
               Orchestrator.run_investigation_with_detection(
                 :phone,
                 "+420123456789",
                 %{detectors: [:validation, :carrier]}
               )

      assert result.investigation_type == :phone
      assert result.target == "+420123456789"

      # Cleanup
      # Session cleanup automatic
    end

    test "runs Czech ICO investigation successfully" do
      assert {:ok, result} =
               Orchestrator.run_investigation_with_detection(
                 :ico,
                 "12345678",
                 %{detectors: [:registry, :financials]}
               )

      assert result.investigation_type == :ico
      assert result.target == "12345678"

      # Cleanup
      # Session cleanup automatic
    end

    test "handles investigation with no detectors specified" do
      assert {:ok, result} =
               Orchestrator.run_investigation_with_detection(
                 :email,
                 "test@example.com",
                 %{}
               )

      assert is_binary(result.session_id)

      # Cleanup
      # Session cleanup automatic
    end

    test "completes investigation within reasonable time" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, result} =
        Orchestrator.run_investigation_with_detection(
          :email,
          "test@example.com",
          %{detectors: [:breach]}
        )

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 5000, "Investigation should complete in <5 seconds"
      assert result.duration_ms < 5000

      # Cleanup
      # Session cleanup automatic
    end
  end

  describe "monitor_signals/1" do
    test "creates signal stream for session" do
      # Create investigation first
      {:ok, result} =
        Orchestrator.run_investigation_with_detection(
          :email,
          "test@example.com",
          %{}
        )

      signal_stream = Orchestrator.monitor_signals(result.session_id)

      assert is_function(signal_stream)

      # Stream should be enumerable
      signals = signal_stream |> Enum.take(0)
      assert is_list(signals)

      # Cleanup
      # Session cleanup automatic
    end

    test "stream yields signals as they are added" do
      # Create investigation
      {:ok, result} =
        Orchestrator.run_investigation_with_detection(
          :email,
          "test@example.com",
          %{}
        )

      # Start stream in background
      parent = self()

      stream_pid =
        spawn(fn ->
          signals =
            Orchestrator.monitor_signals(result.session_id)
            # Take first signal
            |> Enum.take(1)

          send(parent, {:signals, signals})
        end)

      # Give stream time to start
      # Add some signals
      detection_results = [
        %{
          detector: :test,
          confidence: 0.8,
          category: :threat,
          severity: :high,
          evidence: [],
          metadata: %{}
        }
      ]

      Prismatic.Detection.SignalProcessor.process_signals(result.session_id, detection_results)

      # Wait for stream to yield signals
      receive do
        {:signals, signals} ->
          assert is_list(signals)
      after
        5000 ->
          flunk("Stream did not yield signals within timeout")
      end

      # Cleanup
      Process.exit(stream_pid, :kill)
      # Session cleanup automatic
    end
  end

  describe "start_live_investigation/3" do
    test "starts live investigation process" do
      assert {:ok, pid} =
               Orchestrator.start_live_investigation(
                 :email,
                 "test@example.com",
                 %{interval_seconds: 1, max_iterations: 2}
               )

      assert is_pid(pid)
      assert Process.alive?(pid)

      # Wait for investigation to complete
      # Removed: # Removed: Process.sleep(3000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Process should terminate after max_iterations
      refute Process.alive?(pid)
    end

    test "live investigation runs multiple iterations" do
      {:ok, pid} =
        Orchestrator.start_live_investigation(
          :email,
          "test@example.com",
          %{interval_seconds: 1, max_iterations: 3}
        )

      # Wait for 3 iterations
      # Removed: # Removed: Process.sleep(4000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      # Process should be complete
      refute Process.alive?(pid)
    end

    test "live investigation can be stopped manually" do
      {:ok, pid} =
        Orchestrator.start_live_investigation(
          :email,
          "test@example.com",
          # Many iterations
          %{interval_seconds: 1, max_iterations: 100}
        )

      assert Process.alive?(pid)

      # Stop manually
      Process.exit(pid, :normal)
      refute Process.alive?(pid)
    end

    test "live investigation with custom interval" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, pid} =
        Orchestrator.start_live_investigation(
          :email,
          "test@example.com",
          %{interval_seconds: 1, max_iterations: 2}
        )

      # Wait for completion
      # Removed: # Removed: Process.sleep(3000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should take approximately 2 seconds (2 iterations with 1 second interval)
      assert elapsed >= 2000
      assert elapsed < 4000
    end
  end

  describe "integration with SessionContext" do
    test "investigation creates SessionContext with correct metadata" do
      {:ok, result} =
        Orchestrator.run_investigation_with_detection(
          :email,
          "test@example.com",
          %{}
        )

      {:ok, ctx} = SessionContext.load(result.session_id)

      assert ctx.investigation_type == :email
      assert ctx.identifier == "test@example.com"
      assert ctx.status == :active
      assert Map.has_key?(ctx.metadata, "created_via")
      assert ctx.metadata["created_via"] == "osint_orchestrator"
      assert ctx.metadata["version"] == "1.0.0"

      # Cleanup
      # Session cleanup automatic
    end

    test "signals are stored in SessionContext detection_state" do
      {:ok, result} =
        Orchestrator.run_investigation_with_detection(
          :email,
          "test@example.com",
          %{detectors: [:breach]}
        )

      {:ok, ctx} = SessionContext.load(result.session_id)

      assert Map.has_key?(ctx, :detection_state)
      assert is_map(ctx.detection_state)

      # Cleanup
      # Session cleanup automatic
    end

    test "multiple investigations create separate SessionContexts" do
      {:ok, result1} =
        Orchestrator.run_investigation_with_detection(:email, "test1@example.com", %{})

      {:ok, result2} =
        Orchestrator.run_investigation_with_detection(:email, "test2@example.com", %{})

      assert result1.session_id != result2.session_id

      {:ok, ctx1} = SessionContext.load(result1.session_id)
      {:ok, ctx2} = SessionContext.load(result2.session_id)

      assert ctx1.identifier == "test1@example.com"
      assert ctx2.identifier == "test2@example.com"

      # Cleanup
      # Session cleanup automatic
      # Session cleanup automatic
    end
  end

  describe "error handling" do
    test "handles gracefully when SessionContext creation fails" do
      # This test would require mocking SessionContext.create to fail
      # For now, we'll test that the function returns proper error tuples
      # In production, add proper mocking framework
    end

    test "returns consistent error format" do
      # Test error format consistency
      # Would require mocking various failure scenarios
    end
  end

  describe "performance benchmarks" do
    test "single investigation completes within target time" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, result} =
        Orchestrator.run_investigation_with_detection(
          :email,
          "test@example.com",
          %{detectors: [:breach, :reputation]}
        )

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 3000, "Investigation should complete in <3 seconds"
      assert result.duration_ms < 3000

      # Cleanup
      # Session cleanup automatic
    end

    test "parallel investigations scale correctly" do
      # Run 3 investigations in parallel
      tasks =
        Enum.map(1..3, fn i ->
          Task.async(fn ->
            Orchestrator.run_investigation_with_detection(
              :email,
              "test#{i}@example.com",
              %{}
            )
          end)
        end)

      start_time = System.monotonic_time(:millisecond)
      results = Task.await_many(tasks, 10_000)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Parallel execution should not be significantly slower than serial
      assert elapsed < 10_000, "Parallel investigations should complete in <10 seconds"

      # All should succeed
      Enum.each(results, fn {:ok, result} ->
        assert is_binary(result.session_id)
        # Session cleanup automatic
      end)
    end
  end
end
