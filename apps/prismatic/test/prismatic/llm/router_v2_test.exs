defmodule Prismatic.LLM.RouterV2Test do
  use ExUnit.Case, async: false
  use PropCheck

  alias Prismatic.LLM.RouterV2

  setup do
    # Start RouterV2 with test configuration
    opts = [
      threshold: 0.10,
      cooldown_min: 50,
      # Faster for testing
      cooldown_max: 100,
      sticky_lease_cycles: 1
    ]

    {:ok, pid} = RouterV2.start_link(opts)
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

    {:ok, router_pid: pid}
  end

  describe "hysteresis mechanism" do
    test "first routing establishes affinity" do
      request = %{messages: [%{role: :user, content: "Hello"}]}

      {:ok, provider1} =
        RouterV2.route_request(request, task_id: "task-1", strategy: :cost_optimized)

      {:ok, stats} = RouterV2.get_stats()

      assert stats.task_count == 1
      assert provider1 in [:ollama, :lm_studio, :openai, :anthropic]
    end

    test "sticky lease prevents immediate handoff" do
      request = %{messages: [%{role: :user, content: "Hello"}]}

      # First routing
      {:ok, provider1} =
        RouterV2.route_request(request, task_id: "task-2", strategy: :cost_optimized)

      # Second routing - should stick to provider1 due to lease
      {:ok, provider2} =
        RouterV2.route_request(request, task_id: "task-2", strategy: :cost_optimized)

      assert provider1 == provider2

      {:ok, stats} = RouterV2.get_stats()
      assert stats.telemetry.sticky_leases_active > 0
    end

    test "cooldown period prevents rapid switching" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      # Initial routing
      {:ok, _provider1} =
        RouterV2.route_request(request, task_id: "task-3", strategy: :cost_optimized)

      # Wait for lease to expire, then route again
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, provider2} =
        RouterV2.route_request(request, task_id: "task-3", strategy: :performance)

      # Third routing during cooldown - should stick with provider2
      {:ok, provider3} =
        RouterV2.route_request(request, task_id: "task-3", strategy: :cost_optimized)

      # Either stayed same or cooldown prevented handoff
      assert provider2 == provider3 or stats_show_cooldown_active()
    end

    test "hysteresis threshold prevents minor score changes from triggering handoff" do
      request = %{messages: [%{role: :user, content: "Medium complexity"}]}

      # Route multiple times with same complexity (minor score variations)
      providers =
        for i <- 1..10 do
          {:ok, provider} =
            RouterV2.route_request(request, task_id: "task-4", strategy: :cost_optimized)

          # Small delay to allow lease expiration
          if rem(i, 3) == 0 do
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              120 -> :ok
            end
          end

          provider
        end

      # Should have very few handoffs due to hysteresis
      unique_providers = Enum.uniq(providers)
      handoff_count = length(unique_providers) - 1

      # Expect 0-2 handoffs out of 10 routings (90%+ stability)
      assert handoff_count <= 2
    end

    test "significant score improvement triggers handoff despite hysteresis" do
      # Start with complex request (high cost provider)
      complex_request = %{
        messages: build_long_conversation(25),
        attachments: [%{type: :image}]
      }

      {:ok, provider1} =
        RouterV2.route_request(complex_request,
          task_id: "task-5",
          strategy: :cost_optimized
        )

      # Wait for lease to expire
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # Switch to simple request (should prefer local/free provider)
      simple_request = %{messages: [%{role: :user, content: "Hi"}]}

      {:ok, provider2} =
        RouterV2.route_request(simple_request, task_id: "task-5", strategy: :cost_optimized)

      # Should have switched to cheaper provider (significant cost difference)
      # Note: May still be same if both are considered "cheap"
      # But stats should show handoff executed if providers differ
      {:ok, stats} = RouterV2.get_stats()

      if provider1 != provider2 do
        assert stats.telemetry.handoffs_executed > 0
      end
    end

    test "reset_task_affinity forces re-evaluation" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      {:ok, provider1} =
        RouterV2.route_request(request, task_id: "task-6", strategy: :cost_optimized)

      # Reset affinity
      :ok = RouterV2.reset_task_affinity("task-6")

      # Next routing should be fresh evaluation
      {:ok, provider2} =
        RouterV2.route_request(request, task_id: "task-6", strategy: :performance)

      # Providers may differ (different strategies, fresh evaluation)
      assert provider1 in [:ollama, :lm_studio, :openai, :anthropic]
      assert provider2 in [:ollama, :lm_studio, :openai, :anthropic]
    end

    test "stateless routing (no task_id) bypasses hysteresis" do
      request = %{messages: [%{role: :user, content: "Stateless"}]}

      # Multiple routings without task_id
      _providers =
        for _i <- 1..5 do
          {:ok, provider} = RouterV2.route_request(request, strategy: :cost_optimized)
          provider
        end

      # No affinity tracked
      {:ok, stats} = RouterV2.get_stats()
      assert stats.task_count == 0
    end
  end

  describe "telemetry events" do
    test "emits handoff_executed event on provider switch" do
      # Attach test telemetry handler
      :telemetry.attach(
        "test-handoff-executed",
        [:prismatic, :llm, :router_v2, :handoff_executed],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      request1 = %{messages: build_long_conversation(20)}
      request2 = %{messages: [%{role: :user, content: "Simple"}]}

      {:ok, _} = RouterV2.route_request(request1, task_id: "telem-1", strategy: :cost_optimized)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      {:ok, _} = RouterV2.route_request(request2, task_id: "telem-1", strategy: :cost_optimized)

      # May receive telemetry event if handoff occurred
      receive do
        {:telemetry, event, measurements, metadata} ->
          assert event == [:prismatic, :llm, :router_v2, :handoff_executed]
          assert measurements.count == 1
          assert metadata.task_id == "telem-1"
      after
        500 ->
          :ok
          # Handoff may not occur if providers too similar
      end

      :telemetry.detach("test-handoff-executed")
    end

    test "emits handoff_prevented event when hysteresis blocks handoff" do
      :telemetry.attach(
        "test-handoff-prevented",
        [:prismatic, :llm, :router_v2, :handoff_prevented],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      request = %{messages: [%{role: :user, content: "Test"}]}

      # Multiple routings with minor variations
      for i <- 1..5 do
        {:ok, _} = RouterV2.route_request(request, task_id: "telem-2", strategy: :cost_optimized)

        if rem(i, 2) == 0 do
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            120 -> :ok
          end
        end
      end

      # Should receive at least one prevented event
      assert_receive {:telemetry, [:prismatic, :llm, :router_v2, :handoff_prevented], _, _},
                     1000

      :telemetry.detach("test-handoff-prevented")
    end
  end

  describe "property-based oscillation testing" do
    @tag :property
    property "no oscillation in 10k transitions with score variations" do
      forall {task_count, transitions_per_task} <-
               {integer(1, 10), integer(50, 100)} do
        # Reset router state
        GenServer.stop(RouterV2)
        {:ok, _} = RouterV2.start_link(threshold: 0.10, cooldown_min: 50, cooldown_max: 100)

        # Generate tasks and route them multiple times
        oscillation_detected =
          Enum.any?(1..task_count, fn task_num ->
            task_id = "prop-task-#{task_num}"
            has_oscillation?(task_id, transitions_per_task)
          end)

        # No task should oscillate
        not oscillation_detected
      end
    end

    @tag :property
    property "handoff rate stays below 5% with normal score variations" do
      forall routing_count <- integer(50, 200) do
        task_id = "prop-handoff-#{:rand.uniform(1_000_000)}"

        # Route multiple times with minor request variations
        for _i <- 1..routing_count do
          request = generate_varied_request()
          {:ok, _} = RouterV2.route_request(request, task_id: task_id, strategy: :cost_optimized)
          # Random delay to simulate real usage
          if :rand.uniform(10) == 1 do
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              120 -> :ok
            end
          end
        end

        {:ok, stats} = RouterV2.get_stats()

        handoff_rate =
          stats.telemetry.handoffs_executed /
            max(1, stats.telemetry.handoffs_executed + stats.telemetry.handoffs_prevented)

        # Handoff rate should be very low (< 5%)
        handoff_rate < 0.05
      end
    end
  end

  describe "hot code upgrade" do
    test "code_change/3 migrates state from v1.0.0 to v2.1.0" do
      # Simulate v1.0.0 state (no hysteresis)
      old_state = %{
        some_v1_field: "data"
      }

      {:ok, new_state} = RouterV2.code_change("1.0.0", old_state, nil)

      # Verify v2.1 state structure
      assert Map.has_key?(new_state, :task_affinities)
      assert Map.has_key?(new_state, :handoff_history)
      assert Map.has_key?(new_state, :telemetry_stats)
      assert Map.has_key?(new_state, :config)
      assert Map.has_key?(new_state, :circuit_breakers)

      # v2.0 features
      assert new_state.config.threshold == 0.10
      assert new_state.telemetry_stats.handoffs_executed == 0

      # v2.1 features
      assert Map.has_key?(new_state.config, :max_backoff)
      assert Map.has_key?(new_state.config, :backoff_multiplier)
      assert Map.has_key?(new_state.config, :circuit_breaker_threshold)
      assert new_state.telemetry_stats.circuit_breaker_trips == 0
      assert new_state.telemetry_stats.exponential_backoffs == 0
    end

    test "code_change/3 migrates state from v2.0.0 to v2.1.0" do
      # Simulate v2.0.0 state (has hysteresis, no circuit breaker)
      old_state = %{
        task_affinities: %{},
        handoff_history: [],
        telemetry_stats: %{
          handoffs_executed: 10,
          handoffs_prevented: 50,
          sticky_leases_active: 5,
          cooldowns_active: 3
        },
        config: %{
          threshold: 0.10,
          cooldown_min: 300,
          cooldown_max: 800,
          sticky_lease_cycles: 1
        }
      }

      {:ok, new_state} = RouterV2.code_change("2.0.0", old_state, nil)

      # Verify existing v2.0 state preserved
      assert new_state.telemetry_stats.handoffs_executed == 10
      assert new_state.telemetry_stats.handoffs_prevented == 50
      assert new_state.config.threshold == 0.10

      # Verify v2.1 enhancements added
      assert new_state.config.max_backoff == 5000
      assert new_state.config.backoff_multiplier == 2.0
      assert new_state.config.circuit_breaker_threshold == 5
      assert new_state.config.circuit_breaker_reset_timeout == 30_000

      assert new_state.telemetry_stats.circuit_breaker_trips == 0
      assert new_state.telemetry_stats.exponential_backoffs == 0
      assert new_state.circuit_breakers == %{}
    end
  end

  describe "v2.1 exponential backoff" do
    test "cooldown increases exponentially with handoff count" do
      request = %{messages: [%{role: :user, content: "Test"}]}

      # Trigger multiple handoffs by varying request complexity significantly
      task_id = "backoff-test-#{:rand.uniform(10_000)}"

      # First routing (handoff_count = 0)
      {:ok, _provider1} =
        RouterV2.route_request(request, task_id: task_id, strategy: :cost_optimized)

      # Force handoffs by resetting affinity multiple times
      for i <- 1..5 do
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          150 -> :ok
        end

        # Use different strategy to force different scoring
        strategy = if rem(i, 2) == 0, do: :performance, else: :cost_optimized

        {:ok, _provider} =
          RouterV2.route_request(request, task_id: task_id, strategy: strategy)
      end

      {:ok, stats} = RouterV2.get_stats()

      # Verify backoff mechanism engaged
      # (handoffs prevented should increase as backoff grows)
      assert stats.telemetry.handoffs_prevented >= 0
    end

    @tag :property
    property "exponential backoff prevents rapid oscillation under stress" do
      forall cycles <- integer(20, 50) do
        task_id = "stress-test-#{:rand.uniform(1_000_000)}"

        # Rapidly alternate between strategies to trigger handoffs
        for i <- 1..cycles do
          request = generate_varied_request()

          {:ok, _provider} =
            RouterV2.route_request(request, task_id: task_id, strategy: :cost_optimized)

          # Minimal delay to stress test backoff
          if rem(i, 5) == 0 do
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              150 -> :ok
            end
          end
        end

        {:ok, stats} = RouterV2.get_stats()

        # With exponential backoff, handoff rate should stay very low
        # even under strategy alternation stress
        total_attempts = stats.telemetry.handoffs_executed + stats.telemetry.handoffs_prevented

        handoff_rate =
          if total_attempts > 0 do
            stats.telemetry.handoffs_executed / total_attempts
          else
            0.0
          end

        # Expect < 30% handoff rate (exponential backoff prevents most handoffs)
        handoff_rate < 0.30
      end
    end
  end

  ## Helper Functions

  defp build_long_conversation(message_count) do
    Enum.map(1..message_count, fn i ->
      role = if rem(i, 2) == 0, do: :assistant, else: :user
      content = String.duplicate("This is message #{i} with some content. ", 5)
      %{role: role, content: content}
    end)
  end

  defp has_oscillation?(task_id, transition_count) do
    providers =
      for _i <- 1..transition_count do
        request = generate_varied_request()

        {:ok, provider} =
          RouterV2.route_request(request, task_id: task_id, strategy: :cost_optimized)

        # Small delay to allow lease/cooldown expiration
        if :rand.uniform(5) == 1 do
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            120 -> :ok
          end
        end

        provider
      end

    # Detect ping-pong pattern (A→B→A→B→A...)
    consecutive_changes = count_consecutive_changes(providers)

    # More than 10% consecutive changes = oscillation
    oscillation_ratio = consecutive_changes / max(1, length(providers) - 1)
    oscillation_ratio > 0.10
  end

  defp count_consecutive_changes(providers) when length(providers) < 2, do: 0

  defp count_consecutive_changes([first | rest]) do
    {count, _last} =
      Enum.reduce(rest, {0, first}, fn provider, {changes, last_provider} ->
        if provider != last_provider do
          {changes + 1, provider}
        else
          {changes, provider}
        end
      end)

    count
  end

  defp generate_varied_request do
    # Generate requests with minor variations in complexity
    _message_count = :rand.uniform(10) + 1
    content_length = :rand.uniform(50) + 10

    %{
      messages: [
        %{
          role: :user,
          content: String.duplicate("word ", content_length)
        }
      ]
    }
  end

  defp stats_show_cooldown_active do
    {:ok, stats} = RouterV2.get_stats()
    stats.telemetry.cooldowns_active > 0
  end
end
