defmodule PrismaticWeb.LLM.RoutingControlLiveTest do
  @moduledoc """
  LiveView testy pro LLM Control Surface & Routing Inspector

  Testuje:
  - Router/Agent selector interactions
  - Decision trace panel functionality
  - Fallback switching behavior
  - Context/blackboard preview updates
  - Real-time telemetry event handling
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Prismatic.LLM.ProviderRegistry
  alias Prismatic.LLM.Router

  @endpoint PrismaticWeb.Endpoint

  describe "LLM Control Surface mount/3" do
    test "mounts successfully with default state", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm/control")

      assert html =~ "🎛️ LLM Control Surface & Routing Inspector"
      assert html =~ "🔀 Router & Provider Selection"
      assert html =~ "🔍 Decision Trace"
      assert html =~ "📊 Context Preview"
      assert html =~ "🖥️ Blackboard Preview"
    end

    test "loads provider health data on mount", %{conn: conn} do
      # Mock provider registry
      expect(ProviderRegistry, :health_check_all, fn ->
        {:ok,
         %{
           openai: %{healthy: true, latency_ms: 150},
           anthropic: %{healthy: true, latency_ms: 200},
           ollama: %{healthy: false, latency_ms: nil}
         }}
      end)

      {:ok, view, _html} = live(conn, ~p"/llm/control")

      assert has_element?(view, "option[value='openai']")
      assert has_element?(view, "option[value='anthropic']")
      assert has_element?(view, "option[value='ollama']")
    end
  end

  describe "routing strategy selection" do
    test "changes routing strategy successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Default strategy should be cost_optimized
      assert render(view) =~ "Cost Optimized"

      # Change to performance strategy
      view
      |> form("select[name='strategy']", %{strategy: "performance"})
      |> render_change()

      assert has_element?(view, "option[value='performance'][selected]")

      # Should add decision trace entry
      assert render(view) =~ "Strategy changed to performance"
    end

    test "updates decision trace when strategy changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Change strategy
      view
      |> element("select[name='strategy']")
      |> render_change(%{strategy: "capability"})

      # Check decision trace contains the change
      assert render(view) =~ "Strategy changed to capability"
    end
  end

  describe "provider selection" do
    test "allows manual provider override", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Default should be auto
      assert has_element?(view, "option[value='auto'][selected]")

      # Change to specific provider
      view
      |> element("select[name='provider']")
      |> render_change(%{provider: "openai"})

      assert has_element?(view, "option[value='openai'][selected]")
      assert render(view) =~ "Provider manually set to openai"
    end
  end

  describe "fallback configuration" do
    test "toggles fallback enabled/disabled", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Default should be enabled
      assert has_element?(view, "input[type='checkbox'][checked]")

      # Toggle fallback off
      view
      |> element("input[type='checkbox']")
      |> render_click()

      refute has_element?(view, "input[type='checkbox'][checked]")
      assert render(view) =~ "Fallback disabled"
    end

    test "updates fallback providers list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Update fallback providers
      view
      |> element("input[name='providers']")
      |> render_change(%{providers: "anthropic,openai,ollama"})

      assert render(view) =~ "Fallback providers set to [:anthropic, :openai, :ollama]"
    end
  end

  describe "routing execution" do
    test "executes routing test with valid prompt", %{conn: conn} do
      # Mock successful routing
      expect(Router, :route_request, fn _request, _opts ->
        {:ok, :openai}
      end)

      expect(Router, :estimate_complexity, fn _request ->
        :simple
      end)

      expect(Router, :estimate_cost, fn _request, :openai ->
        {:ok, 0.002}
      end)

      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Enter prompt text
      view
      |> element("textarea[name='prompt']")
      |> render_change(%{prompt: "Test prompt for routing"})

      # Execute routing
      view
      |> element("button", "🚀 Execute Routing Test")
      |> render_click()

      # Should show loading state initially
      assert render(view) =~ "Starting routing decision process"

      # Process async message
      send(
        view.pid,
        {:execute_route_test, "Test prompt for routing", :cost_optimized, :auto, true, [:anthropic, :openai]}
      )

      # Should show successful result
      assert render(view) =~ "✅ Routing Result"
      assert render(view) =~ "openai"
      assert render(view) =~ "simple"
      assert render(view) =~ "$0.002000"
    end

    test "shows error when prompt is empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Try to execute without prompt
      view
      |> element("button", "🚀 Execute Routing Test")
      |> render_click()

      assert render(view) =~ "Zadejte prompt pro testování routingu"
    end

    test "handles routing failure with fallback", %{conn: conn} do
      # Mock primary routing failure
      expect(Router, :route_request, 2, fn request, opts ->
        case Keyword.get(opts, :preferred_provider) do
          nil -> {:error, :no_providers_available}
          :anthropic -> {:ok, :anthropic}
        end
      end)

      expect(Router, :estimate_complexity, fn _request ->
        :moderate
      end)

      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Enter prompt and execute
      view
      |> element("textarea[name='prompt']")
      |> render_change(%{prompt: "Test prompt"})

      view
      |> element("button", "🚀 Execute Routing Test")
      |> render_click()

      # Process async routing
      send(view.pid, {:execute_route_test, "Test prompt", :cost_optimized, :auto, true, [:anthropic, :openai]})

      # Should show fallback attempt
      assert render(view) =~ "Primary routing failed"
      assert render(view) =~ "Trying fallback providers"
    end
  end

  describe "decision trace functionality" do
    test "displays decision trace entries with timestamps", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Change strategy to generate trace entry
      view
      |> element("select[name='strategy']")
      |> render_change(%{strategy: "performance"})

      # Should show timestamp and message
      html = render(view)
      # timestamp pattern
      assert html =~ ~r/\d{2}:\d{2}:\d{2}/
      assert html =~ "Strategy changed to performance"
    end

    test "clears decision trace when requested", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Generate some trace entries
      view
      |> element("select[name='strategy']")
      |> render_change(%{strategy: "performance"})

      assert render(view) =~ "Strategy changed to performance"

      # Clear trace
      view
      |> element("button", "Clear")
      |> render_click()

      assert render(view) =~ "No routing decisions yet"
    end

    test "limits trace entries to 20 most recent", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Generate more than 20 entries
      for i <- 1..25 do
        send(view.pid, {:add_trace_entry, "Test entry #{i}"})
      end

      html = render(view)

      # Should contain recent entries but not earliest ones
      assert html =~ "Test entry 25"
      # Entry 6 should be 20th from end
      assert html =~ "Test entry 6"
      # Entry 5 should be dropped
      refute html =~ "Test entry 5"
    end
  end

  describe "context and blackboard preview" do
    test "displays context preview data", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm/control")

      assert html =~ "📊 Context Preview"
      assert html =~ "Active Sessions"
      assert html =~ "Cache Size"
      assert html =~ "Last Updated"
    end

    test "refreshes context data when requested", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Click refresh button
      view
      |> element("button", "Refresh")
      |> render_click()

      # Should update context data (exact values will vary)
      html = render(view)
      assert html =~ ~r/Active Sessions/
      assert html =~ ~r/Cache Size/
    end

    test "displays blackboard data when available", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Simulate blackboard data update
      blackboard_data = %{
        active_agents: [:agent_1, :agent_2],
        tasks_queued: 5,
        last_coordination: DateTime.utc_now()
      }

      send(view.pid, {:blackboard_update, blackboard_data})

      html = render(view)
      assert html =~ "Active Agents"
      assert html =~ "agent_1, agent_2"
      assert html =~ "Tasks Queued"
      assert html =~ "5"
    end

    test "shows empty state when no blackboard data", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm/control")

      assert html =~ "No blackboard data available"
    end
  end

  describe "provider health monitoring" do
    test "displays provider health status with indicators", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Simulate provider health update
      health_data = %{
        openai: %{healthy: true, latency_ms: 150},
        anthropic: %{healthy: true, latency_ms: 200},
        ollama: %{healthy: false, latency_ms: nil}
      }

      send(view.pid, {:provider_health_update, health_data})

      html = render(view)
      # Healthy indicator
      assert html =~ "✅"
      # Unhealthy indicator
      assert html =~ "❌"
      assert html =~ "150ms"
      assert html =~ "200ms"
    end

    test "updates health status periodically", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Simulate periodic refresh message
      send(view.pid, :refresh_providers)

      # Should not crash and should update provider health
      html = render(view)
      assert html =~ "🏥 Provider Health"
    end
  end

  describe "telemetry events" do
    test "emits telemetry start event when routing begins", %{conn: conn} do
      expect(Router, :route_request, fn _request, _opts ->
        {:ok, :openai}
      end)

      expect(Router, :estimate_complexity, fn _request ->
        :simple
      end)

      expect(Router, :estimate_cost, fn _request, :openai ->
        {:ok, 0.002}
      end)

      # Subscribe to telemetry events
      test_pid = self()

      :telemetry.attach_many(
        "test-routing-telemetry",
        [
          [:prismatic, :llm, :route, :start],
          [:prismatic, :llm, :route, :stop],
          [:prismatic, :llm, :route, :error]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, view, _html} = live(conn, ~p"/llm/control")

      # Enter prompt and execute
      view
      |> element("textarea[name='prompt']")
      |> render_change(%{prompt: "Test prompt"})

      view
      |> element("button", "🚀 Execute Routing Test")
      |> render_click()

      # Process routing
      send(view.pid, {:execute_route_test, "Test prompt", :cost_optimized, :auto, true, [:anthropic]})

      # Should receive telemetry events
      assert_receive {:telemetry, [:prismatic, :llm, :route, :start], _measurements, metadata}
      assert metadata.strategy == :cost_optimized
      assert metadata.provider == :auto
      assert metadata.prompt_length == 11

      assert_receive {:telemetry, [:prismatic, :llm, :route, :stop], _measurements, metadata}
      assert metadata.selected_provider == :openai

      # Cleanup
      :telemetry.detach("test-routing-telemetry")
    end
  end

  describe "property-based testing" do
    @tag :property
    test "router determinism with same input", %{conn: conn} do
      use PropCheck

      property "same routing input produces consistent results" do
        forall {strategy, prompt, provider} <- {
                 oneof([:cost_optimized, :performance, :capability, :load_balanced, :random]),
                 non_empty(utf8()),
                 oneof([:auto, :openai, :anthropic, :ollama])
               } do
          # Mock consistent routing response
          expect(Router, :route_request, 2, fn _request, _opts ->
            {:ok, :openai}
          end)

          expect(Router, :estimate_complexity, 2, fn _request ->
            :simple
          end)

          expect(Router, :estimate_cost, 2, fn _request, :openai ->
            {:ok, 0.002}
          end)

          {:ok, view, _html} = live(conn, ~p"/llm/control")

          # Execute routing twice with same parameters
          result1 = execute_routing_test(view, strategy, prompt, provider)
          result2 = execute_routing_test(view, strategy, prompt, provider)

          # Results should be deterministic
          result1 == result2
        end
      end
    end
  end

  # Helper functions

  defp execute_routing_test(view, strategy, prompt, provider) do
    # Set strategy
    view
    |> element("select[name='strategy']")
    |> render_change(%{strategy: Atom.to_string(strategy)})

    # Set provider
    view
    |> element("select[name='provider']")
    |> render_change(%{provider: Atom.to_string(provider)})

    # Set prompt
    view
    |> element("textarea[name='prompt']")
    |> render_change(%{prompt: prompt})

    # Execute routing
    view
    |> element("button", "🚀 Execute Routing Test")
    |> render_click()

    # Process async routing
    send(view.pid, {:execute_route_test, prompt, strategy, provider, true, [:anthropic, :openai]})

    # Return result state
    view.assigns.routing_result
  end
end
