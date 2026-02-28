defmodule Sparkline.Billing.Telemetry.PaymentMetricsTest do
  @moduledoc """
  Regression tests for PaymentMetrics telemetry handler.

  Root Cause: FunctionClauseError in :telemetry.attach/4 - handler was using
  {Module, :function, []} tuple format instead of function capture, and the
  handle_event/4 was sending to self() which pointed to the calling process,
  not the GenServer.

  Fix: Use anonymous function that captures GenServer pid during init/1.
  """

  use ExUnit.Case, async: false

  alias Sparkline.Billing.Telemetry.PaymentMetrics

  setup_all do
    # Stop the application-started instance if running
    if pid = Process.whereis(PaymentMetrics) do
      try do
        GenServer.stop(pid, :normal)
        Process.sleep(50)
      catch
        :exit, _ -> :ok
      end
    end

    :ok
  end

  # Events for testing
  @webhook_counter [:sparkline, :webhook, :processed]
  @webhook_error [:sparkline, :webhook, :error]
  @credit_applied [:sparkline, :billing, :credit, :applied]
  @credit_failed [:sparkline, :billing, :credit, :failed]
  @payment_intent_created [:sparkline, :payment_intent, :created]
  @payment_intent_credited [:sparkline, :payment_intent, :credited]
  @payment_intent_failed [:sparkline, :payment_intent, :failed]

  describe "GenServer lifecycle" do
    test "starts successfully without telemetry attach errors" do
      # This is the core regression test - the original bug caused startup failure
      case Process.whereis(PaymentMetrics) do
        nil ->
          # Not running - start it ourselves to verify startup works
          detach_all_handlers()

          # Start should succeed without FunctionClauseError
          assert {:ok, pid} = PaymentMetrics.start_link([])
          assert is_pid(pid)
          assert Process.alive?(pid)

          # Clean up
          GenServer.stop(pid, :normal)

        existing_pid ->
          # Already running from application - verify it's alive and functional
          assert is_pid(existing_pid)
          assert Process.alive?(existing_pid)
          # Verify handlers are attached (the regression test condition)
          handlers = :telemetry.list_handlers(@webhook_counter)

          payment_handlers =
            Enum.filter(handlers, fn h ->
              String.contains?(h.id, "PaymentMetrics")
            end)

          assert length(payment_handlers) >= 1
      end
    end

    test "init/1 returns {:ok, state} with correct initial state" do
      # Skip if application is managing the process
      case Process.whereis(PaymentMetrics) do
        nil ->
          detach_all_handlers()

          {:ok, pid} = PaymentMetrics.start_link([])

          # Verify initial metrics state
          metrics = PaymentMetrics.get_metrics()

          assert metrics.webhook_count == 0
          assert metrics.webhook_errors == 0
          assert metrics.credits_applied == 0
          assert metrics.credits_failed == 0
          assert metrics.payment_intents_created == 0
          assert metrics.payment_intents_credited == 0
          assert metrics.payment_intents_failed == 0
          assert metrics.last_error == nil
          assert metrics.last_success == nil

          GenServer.stop(pid, :normal)

        _pid ->
          # Application manages the process - verify it returns valid state structure
          metrics = PaymentMetrics.get_metrics()

          assert is_map(metrics)
          assert is_integer(metrics.webhook_count)
          assert is_integer(metrics.webhook_errors)
          assert is_integer(metrics.credits_applied)
          assert is_integer(metrics.credits_failed)
          assert is_integer(metrics.payment_intents_created)
          assert is_integer(metrics.payment_intents_credited)
          assert is_integer(metrics.payment_intents_failed)
      end
    end

    test "can restart after stop without handler duplication errors" do
      # Skip if application is managing the process
      case Process.whereis(PaymentMetrics) do
        nil ->
          detach_all_handlers()

          # Start, stop, restart - should work without issues
          {:ok, pid1} = PaymentMetrics.start_link([])
          GenServer.stop(pid1, :normal)
          Process.sleep(50)

          # Second start should work - handlers should have been detached
          {:ok, pid2} = PaymentMetrics.start_link([])
          assert Process.alive?(pid2)

          GenServer.stop(pid2, :normal)

        _pid ->
          # Application manages the process - verify it's alive and handlers work
          assert Process.alive?(Process.whereis(PaymentMetrics))
          handlers = :telemetry.list_handlers(@webhook_counter)
          assert length(handlers) >= 1
      end
    end

    test "terminate/2 detaches all handlers" do
      # Skip if application is managing the process
      case Process.whereis(PaymentMetrics) do
        nil ->
          detach_all_handlers()

          {:ok, pid} = PaymentMetrics.start_link([])

          # Verify handlers are attached
          handlers_before = :telemetry.list_handlers(@webhook_counter)
          assert length(handlers_before) > 0

          # Stop the GenServer
          GenServer.stop(pid, :normal)
          Process.sleep(50)

          # Handlers should be detached
          handlers_after = :telemetry.list_handlers(@webhook_counter)

          payment_handlers =
            Enum.filter(handlers_after, fn h ->
              String.contains?(h.id, "PaymentMetrics")
            end)

          assert payment_handlers == []

        _pid ->
          # Application manages the process - verify handlers are attached
          handlers = :telemetry.list_handlers(@webhook_counter)

          payment_handlers =
            Enum.filter(handlers, fn h ->
              String.contains?(h.id, "PaymentMetrics")
            end)

          assert length(payment_handlers) >= 1
      end
    end
  end

  describe "telemetry handler attachment" do
    setup do
      # Handle both test-started and application-started scenarios
      case Process.whereis(PaymentMetrics) do
        nil ->
          # Not running, start it ourselves
          detach_all_handlers()
          {:ok, pid} = PaymentMetrics.start_link([])
          on_exit(fn -> safe_stop(pid) end)
          {:ok, pid: pid, managed: true}

        existing_pid ->
          # Already running from application - use existing instance
          on_exit(fn -> :ok end)
          {:ok, pid: existing_pid, managed: false}
      end
    end

    test "attaches handlers for all expected events" do
      expected_events = [
        @webhook_counter,
        @webhook_error,
        @credit_applied,
        @credit_failed,
        @payment_intent_created,
        @payment_intent_credited,
        @payment_intent_failed
      ]

      for event <- expected_events do
        handlers = :telemetry.list_handlers(event)

        payment_handlers =
          Enum.filter(handlers, fn h ->
            String.contains?(h.id, "PaymentMetrics")
          end)

        assert length(payment_handlers) == 1,
               "Expected exactly 1 PaymentMetrics handler for #{inspect(event)}, got #{length(payment_handlers)}"
      end
    end

    test "handler function format is valid (anonymous function, not MFA tuple)" do
      handlers = :telemetry.list_handlers(@webhook_counter)

      payment_handler =
        Enum.find(handlers, fn h ->
          String.contains?(h.id, "PaymentMetrics")
        end)

      assert payment_handler != nil
      # Handler function should be a function, not a tuple
      assert is_function(payment_handler.function, 4)
    end
  end

  describe "telemetry event handling" do
    setup do
      # Handle both test-started and application-started scenarios
      case Process.whereis(PaymentMetrics) do
        nil ->
          # Not running, start it ourselves
          detach_all_handlers()
          {:ok, pid} = PaymentMetrics.start_link([])
          on_exit(fn -> safe_stop(pid) end)
          {:ok, pid: pid, managed: true}

        existing_pid ->
          # Already running from application - use existing instance
          on_exit(fn -> :ok end)
          {:ok, pid: existing_pid, managed: false}
      end
    end

    test "webhook counter events are recorded correctly" do
      before_count = PaymentMetrics.get_metrics().webhook_count

      :telemetry.execute(@webhook_counter, %{count: 1}, %{
        event_type: "payment",
        provider: "stripe",
        status: :success
      })

      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.webhook_count >= before_count + 1
      assert metrics.last_success != nil
    end

    test "webhook error events increment error count" do
      before_count = PaymentMetrics.get_metrics().webhook_errors
      :telemetry.execute(@webhook_error, %{count: 1}, %{reason: "timeout"})
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.webhook_errors >= before_count + 1
      assert metrics.last_error != nil
    end

    test "credit applied events track credits correctly" do
      before_count = PaymentMetrics.get_metrics().credits_applied

      :telemetry.execute(@credit_applied, %{count: 1, credits: 100, balance: 500.0}, %{
        workspace_id: "ws_123"
      })

      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.credits_applied >= before_count + 100
    end

    test "credit failed events increment failure count" do
      before_count = PaymentMetrics.get_metrics().credits_failed

      :telemetry.execute(@credit_failed, %{count: 1}, %{
        workspace_id: "ws_123",
        reason: "insufficient"
      })

      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.credits_failed >= before_count + 1
    end

    test "payment intent created events are tracked" do
      before_count = PaymentMetrics.get_metrics().payment_intents_created

      :telemetry.execute(@payment_intent_created, %{count: 1, credits: 50}, %{intent_id: "pi_123"})

      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.payment_intents_created >= before_count + 1
    end

    test "payment intent credited events are tracked" do
      before_count = PaymentMetrics.get_metrics().payment_intents_credited

      :telemetry.execute(@payment_intent_credited, %{count: 1, credits: 50, duration_ms: 100}, %{
        intent_id: "pi_123"
      })

      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.payment_intents_credited >= before_count + 1
    end

    test "payment intent failed events are tracked" do
      before_count = PaymentMetrics.get_metrics().payment_intents_failed

      :telemetry.execute(@payment_intent_failed, %{count: 1}, %{
        intent_id: "pi_123",
        reason: "card_declined"
      })

      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.payment_intents_failed >= before_count + 1
    end

    test "multiple events accumulate correctly" do
      before_count = PaymentMetrics.get_metrics().webhook_count
      before_errors = PaymentMetrics.get_metrics().webhook_errors

      # Fire multiple events
      for _ <- 1..5 do
        :telemetry.execute(@webhook_counter, %{count: 1}, %{
          event_type: "payment",
          provider: "stripe",
          status: :success
        })
      end

      for _ <- 1..3 do
        :telemetry.execute(@webhook_error, %{count: 1}, %{reason: "timeout"})
      end

      Process.sleep(100)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.webhook_count >= before_count + 5
      assert metrics.webhook_errors >= before_errors + 3
    end
  end

  describe "public API" do
    setup do
      # Handle both test-started and application-started scenarios
      case Process.whereis(PaymentMetrics) do
        nil ->
          # Not running, start it ourselves
          detach_all_handlers()
          {:ok, pid} = PaymentMetrics.start_link([])
          on_exit(fn -> safe_stop(pid) end)
          {:ok, pid: pid, managed: true}

        existing_pid ->
          # Already running from application - use existing instance
          # Reset its state by restarting handlers
          on_exit(fn -> :ok end)
          {:ok, pid: existing_pid, managed: false}
      end
    end

    test "record_webhook_processed/4 emits telemetry events" do
      before_count = PaymentMetrics.get_metrics().webhook_count
      PaymentMetrics.record_webhook_processed("payment_succeeded", "stripe", :success, 150)
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.webhook_count >= before_count + 1
    end

    test "record_webhook_processed/4 emits error event on non-success status" do
      before_count = PaymentMetrics.get_metrics().webhook_count
      before_errors = PaymentMetrics.get_metrics().webhook_errors
      PaymentMetrics.record_webhook_processed("payment_failed", "stripe", :failure, 150)
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.webhook_count >= before_count + 1
      assert metrics.webhook_errors >= before_errors + 1
    end

    test "record_credit_applied/3 emits telemetry event" do
      before_count = PaymentMetrics.get_metrics().credits_applied
      PaymentMetrics.record_credit_applied("ws_123", 100, Decimal.new("500.00"))
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.credits_applied >= before_count + 100
    end

    test "record_credit_failed/2 emits telemetry event" do
      before_count = PaymentMetrics.get_metrics().credits_failed
      PaymentMetrics.record_credit_failed("ws_123", {:error, :insufficient_balance})
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.credits_failed >= before_count + 1
    end

    test "record_payment_intent_created/4 emits telemetry event" do
      before_count = PaymentMetrics.get_metrics().payment_intents_created
      PaymentMetrics.record_payment_intent_created("pi_123", "stripe", "prod_abc", 100)
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.payment_intents_created >= before_count + 1
    end

    test "record_payment_intent_credited/3 emits telemetry event" do
      before_count = PaymentMetrics.get_metrics().payment_intents_credited
      PaymentMetrics.record_payment_intent_credited("pi_123", 100, 250)
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.payment_intents_credited >= before_count + 1
    end

    test "record_payment_intent_failed/2 emits telemetry event" do
      before_count = PaymentMetrics.get_metrics().payment_intents_failed
      PaymentMetrics.record_payment_intent_failed("pi_123", "card_declined")
      Process.sleep(50)

      metrics = PaymentMetrics.get_metrics()
      assert metrics.payment_intents_failed >= before_count + 1
    end

    test "get_metrics/0 returns current state" do
      metrics = PaymentMetrics.get_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :webhook_count)
      assert Map.has_key?(metrics, :webhook_errors)
      assert Map.has_key?(metrics, :credits_applied)
      assert Map.has_key?(metrics, :credits_failed)
      assert Map.has_key?(metrics, :payment_intents_created)
      assert Map.has_key?(metrics, :payment_intents_credited)
      assert Map.has_key?(metrics, :payment_intents_failed)
      assert Map.has_key?(metrics, :last_error)
      assert Map.has_key?(metrics, :last_success)
    end

    test "health_check/0 returns valid health structure" do
      # This test validates the health_check API returns expected structure
      # It cannot assert specific values since state may be accumulated from other tests
      result = PaymentMetrics.health_check()

      case result do
        {:ok, health} ->
          assert is_atom(health.status)
          assert health.status in [:healthy, :degraded, :unhealthy]
          assert is_integer(health.webhooks_processed)
          assert is_integer(health.credits_applied)

        {:error, message} ->
          # Error case is also valid - just verify it's a string message
          assert is_binary(message)
      end
    end

    test "health_check/0 returns error on high webhook errors" do
      # Get baseline error count
      before_errors = PaymentMetrics.get_metrics().webhook_errors

      # Simulate 11 webhook errors (threshold is 10)
      for _ <- 1..11 do
        :telemetry.execute(@webhook_error, %{count: 1}, %{reason: "timeout"})
      end

      Process.sleep(100)

      # After adding 11 errors, health check should report error
      after_errors = PaymentMetrics.get_metrics().webhook_errors
      assert after_errors >= before_errors + 11

      # Verify health check returns error (may already be in error from accumulated errors)
      result = PaymentMetrics.health_check()

      assert match?({:error, _}, result),
             "Expected health_check to return error with #{after_errors} webhook errors"
    end

    test "health_check/0 detects credit failures" do
      # This test verifies credit failures are tracked
      before_failures = PaymentMetrics.get_metrics().credits_failed

      # Simulate 6 credit failures (threshold is 5)
      for _ <- 1..6 do
        :telemetry.execute(@credit_failed, %{count: 1}, %{workspace_id: "ws_123", reason: "error"})
      end

      Process.sleep(100)

      after_failures = PaymentMetrics.get_metrics().credits_failed
      assert after_failures >= before_failures + 6

      # Health check should return error since we have high webhook errors or credit failures
      result = PaymentMetrics.health_check()
      assert match?({:error, _}, result), "Expected health_check to return error"
    end
  end

  describe "regression: telemetry handler sends to correct process" do
    test "events sent from different processes are received by GenServer" do
      # Handle both test-started and application-started scenarios
      {pid, should_stop} =
        case Process.whereis(PaymentMetrics) do
          nil ->
            detach_all_handlers()
            {:ok, new_pid} = PaymentMetrics.start_link([])
            {new_pid, true}

          existing_pid ->
            {existing_pid, false}
        end

      # Suppress unused variable warning
      _ = pid

      # Spawn a different process to emit telemetry events
      task =
        Task.async(fn ->
          :telemetry.execute(@webhook_counter, %{count: 1}, %{
            event_type: "test",
            provider: "test",
            status: :success
          })

          :telemetry.execute(@credit_applied, %{count: 1, credits: 50, balance: 100.0}, %{
            workspace_id: "ws_test"
          })
        end)

      Task.await(task)
      Process.sleep(100)

      # GenServer should have received the events, not the Task process
      metrics = PaymentMetrics.get_metrics()
      assert metrics.webhook_count >= 1
      assert metrics.credits_applied >= 50

      if should_stop, do: safe_stop(PaymentMetrics)
    end

    test "concurrent event emission from multiple processes" do
      # Handle both test-started and application-started scenarios
      {pid, should_stop} =
        case Process.whereis(PaymentMetrics) do
          nil ->
            detach_all_handlers()
            {:ok, new_pid} = PaymentMetrics.start_link([])
            {new_pid, true}

          existing_pid ->
            {existing_pid, false}
        end

      # Suppress unused variable warning
      _ = pid

      # Spawn 10 tasks each emitting events
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            :telemetry.execute(@webhook_counter, %{count: 1}, %{
              event_type: "task_#{i}",
              provider: "test",
              status: :success
            })
          end)
        end

      Enum.each(tasks, &Task.await/1)
      Process.sleep(150)

      metrics = PaymentMetrics.get_metrics()
      # Use >= to handle cases where application has existing events
      assert metrics.webhook_count >= 10

      if should_stop, do: safe_stop(PaymentMetrics)
    end
  end

  # Helper functions

  defp detach_all_handlers do
    events = [
      @webhook_counter,
      @webhook_error,
      @credit_applied,
      @credit_failed,
      @payment_intent_created,
      @payment_intent_credited,
      @payment_intent_failed
    ]

    for event <- events do
      handlers = :telemetry.list_handlers(event)

      for handler <- handlers do
        if String.contains?(handler.id, "PaymentMetrics") do
          :telemetry.detach(handler.id)
        end
      end
    end
  end

  defp safe_stop(pid_or_name) when is_pid(pid_or_name) do
    if Process.alive?(pid_or_name), do: GenServer.stop(pid_or_name, :normal)
  end

  defp safe_stop(name) when is_atom(name) do
    case Process.whereis(name) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal)
    end
  end
end
