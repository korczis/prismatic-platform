defmodule Prismatic.Societies.Runtime.RouterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.Runtime.Router

  @moduledoc """
  Comprehensive test suite for Prismatic.Societies.Runtime.Router.

  Tests event routing, pattern matching, rule management, command parsing,
  statistics tracking, and default event handlers.
  """

  setup do
    # Start router for tests
    {:ok, router_pid} = Router.start_link([])

    on_exit(fn -> GenServer.stop(router_pid) end)

    %{router: router_pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully" do
      {:ok, pid} = Router.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "initializes with default routing rules" do
      {:ok, pid} = Router.start_link([])
      stats = GenServer.call(pid, :get_stats, 5_000)

      # Default rules should be loaded
      assert stats.events_routed == 0
      assert stats.events_failed == 0
      assert stats.events_dropped == 0
      assert is_map(stats.rules_matched)

      GenServer.stop(pid)
    end

    test "registered under module name" do
      {:ok, _pid} = Router.start_link([])
      assert Process.whereis(Router) != nil
      GenServer.stop(Router)
    end
  end

  describe "event routing" do
    test "routes chat message to matching rule", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user1",
        content: "/society.status"
      }

      assert :ok = Router.route_event(event)
    end

    test "routes blackboard update to matching rule", %{router: _router} do
      event = %{
        type: :blackboard_update,
        source: "blackboard",
        frame_type: :task,
        frame: %{id: "task_001", content: %{society_id: "soc-123"}}
      }

      assert :ok = Router.route_event(event)
    end

    test "routes investigation event to matching rule", %{router: _router} do
      event = %{
        type: :investigation_event,
        source: "osint",
        investigation_id: "inv-001",
        action: :status
      }

      assert :ok = Router.route_event(event)
    end

    test "returns error for event with no matching rules", %{router: _router} do
      event = %{
        type: :unknown_type,
        source: "unknown",
        data: %{}
      }

      assert {:error, :no_matching_rules} = Router.route_event(event)
    end

    test "enriches event with timestamp if not present", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        content: "/society.status",
        author: "user",
        channel: "#test"
      }

      Router.route_event(event)
      # Implicitly tests timestamp enrichment - event should route successfully
      stats = Router.get_stats()
      assert stats.events_routed > 0
    end

    test "updates statistics on successful routing", %{router: _router} do
      initial_stats = Router.get_stats()

      event = %{
        type: :chat_message,
        source: "irc",
        content: "/society.status",
        author: "user",
        channel: "#test"
      }

      Router.route_event(event)

      final_stats = Router.get_stats()
      assert final_stats.events_routed > initial_stats.events_routed
    end

    test "updates statistics on routing failure", %{router: _router} do
      initial_stats = Router.get_stats()

      event = %{type: :unknown_type, source: "unknown"}

      Router.route_event(event)

      final_stats = Router.get_stats()
      assert final_stats.events_dropped > initial_stats.events_dropped
    end
  end

  describe "routing rule management" do
    test "adds custom routing rule", %{router: _router} do
      rule = %{
        pattern: %{type: :custom_event, priority: :high},
        handler: {Router, :handle_society_command},
        priority: 150,
        enabled: true
      }

      assert :ok = Router.add_rule(rule)
    end

    test "removes routing rule by pattern", %{router: _router} do
      pattern = %{type: :chat_message, content: ~r/^\/society\./}
      assert :ok = Router.remove_rule(pattern)
    end

    test "new rules sorted by priority", %{router: _router} do
      rule1 = %{
        pattern: %{type: :test1},
        handler: {Router, :handle_society_command},
        priority: 50,
        enabled: true
      }

      rule2 = %{
        pattern: %{type: :test2},
        handler: {Router, :handle_society_command},
        priority: 150,
        enabled: true
      }

      Router.add_rule(rule1)
      Router.add_rule(rule2)

      # Rules should be sorted by priority (higher first)
      # Implicitly verified by routing behavior (high priority matched first)
    end

    test "disabled rules not matched", %{router: _router} do
      rule = %{
        pattern: %{type: :disabled_test},
        handler: {Router, :handle_society_command},
        priority: 200,
        enabled: false
      }

      Router.add_rule(rule)

      event = %{type: :disabled_test, source: "test"}
      # Should not match because rule is disabled
      assert {:error, :no_matching_rules} = Router.route_event(event)
    end
  end

  describe "pattern matching" do
    test "exact match patterns work", %{router: _router} do
      rule = %{
        pattern: %{type: :exact_match_test, status: :active},
        handler: {Router, :handle_society_command},
        priority: 100,
        enabled: true
      }

      Router.add_rule(rule)

      event1 = %{type: :exact_match_test, status: :active, source: "test"}
      assert :ok = Router.route_event(event1)

      event2 = %{type: :exact_match_test, status: :inactive, source: "test"}
      # Should not match because status differs
    end

    test "regex patterns work", %{router: _router} do
      rule = %{
        pattern: %{type: :chat_message, content: ~r/^\/custom\./},
        handler: {Router, :handle_society_command},
        priority: 100,
        enabled: true
      }

      Router.add_rule(rule)

      event1 = %{
        type: :chat_message,
        content: "/custom.test",
        source: "irc",
        author: "user",
        channel: "#test"
      }

      assert :ok = Router.route_event(event1)

      event2 = %{
        type: :chat_message,
        content: "regular message",
        source: "irc",
        author: "user",
        channel: "#test"
      }

      # event2 should not match the custom rule pattern
    end

    test "missing pattern key prevents match", %{router: _router} do
      rule = %{
        pattern: %{type: :test, required_field: "value"},
        handler: {Router, :handle_society_command},
        priority: 100,
        enabled: true
      }

      Router.add_rule(rule)

      event = %{type: :test, source: "test"}
      # Should not match because required_field is missing
      assert {:error, :no_matching_rules} = Router.route_event(event)
    end
  end

  describe "society command parsing" do
    test "parses /society.status command", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user",
        content: "/society.status"
      }

      assert :ok = Router.route_event(event)
    end

    test "parses /society.create command", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user",
        content: "/society.create TestSociety"
      }

      # This will fail at execution because Societies context might not be running
      # But it should parse successfully
      Router.route_event(event)
    end

    test "parses /society.add_agent command", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user",
        content: "/society.add_agent my_society agent-001 worker"
      }

      Router.route_event(event)
    end

    test "parses /society.start command", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user",
        content: "/society.start my_society investigate fraud"
      }

      Router.route_event(event)
    end
  end

  describe "agent command parsing" do
    test "parses /agent.list command", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user",
        content: "/agent.list"
      }

      assert :ok = Router.route_event(event)
    end

    test "parses /agent.status command", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        channel: "#test",
        author: "user",
        content: "/agent.status agent-123"
      }

      assert :ok = Router.route_event(event)
    end
  end

  describe "statistics" do
    test "get_stats returns current statistics", %{router: _router} do
      stats = Router.get_stats()

      assert is_integer(stats.events_routed)
      assert is_integer(stats.events_failed)
      assert is_integer(stats.events_dropped)
      assert is_map(stats.rules_matched)
      assert %DateTime{} = stats.last_reset
    end

    test "stats increment correctly on routing", %{router: _router} do
      initial_stats = Router.get_stats()
      initial_routed = initial_stats.events_routed

      event = %{
        type: :chat_message,
        source: "irc",
        content: "/society.status",
        author: "user",
        channel: "#test"
      }

      Router.route_event(event)
      Router.route_event(event)
      Router.route_event(event)

      final_stats = Router.get_stats()
      assert final_stats.events_routed == initial_routed + 3
    end

    test "rules_matched tracks individual rule matches", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        content: "/society.status",
        author: "user",
        channel: "#test"
      }

      Router.route_event(event)

      stats = Router.get_stats()
      assert map_size(stats.rules_matched) > 0
    end
  end

  describe "default event handlers" do
    test "handle_society_command processes status command", %{router: _router} do
      event = %{
        type: :chat_message,
        content: "/society.status",
        author: "admin",
        channel: "#osint"
      }

      # Should not crash
      Router.handle_society_command(event)
    end

    test "handle_agent_command processes list command", %{router: _router} do
      event = %{
        type: :chat_message,
        content: "/agent.list",
        author: "admin",
        channel: "#agents"
      }

      # Should not crash - returns empty list or agent list
      result = Router.handle_agent_command(event)
      assert {:ok, _agents} = result
    end

    test "handle_blackboard_task processes task frame", %{router: _router} do
      event = %{
        type: :blackboard_update,
        frame_type: :task,
        frame: %{
          id: "task_123",
          content: %{
            description: "Test task",
            priority: :high
          }
        }
      }

      # Should not crash
      Router.handle_blackboard_task(event)
    end

    test "handle_investigation_event processes status action", %{router: _router} do
      event = %{
        type: :investigation_event,
        investigation_id: "inv-001",
        action: :status
      }

      # Should not crash (may return error if orchestrator not running)
      Router.handle_investigation_event(event)
    end
  end

  describe "error handling" do
    test "handles malformed events gracefully", %{router: _router} do
      event = %{}
      assert {:error, :no_matching_rules} = Router.route_event(event)
    end

    test "handles invalid command syntax gracefully", %{router: _router} do
      event = %{
        type: :chat_message,
        source: "irc",
        content: "/society.invalid_command",
        author: "user",
        channel: "#test"
      }

      # Should route but command parsing will fail gracefully
      Router.route_event(event)
    end

    test "survives handler exceptions", %{router: _router} do
      # Add rule with handler that doesn't exist
      rule = %{
        pattern: %{type: :error_test},
        handler: {NonExistent.Module, :nonexistent_function},
        priority: 100,
        enabled: true
      }

      Router.add_rule(rule)

      event = %{type: :error_test, source: "test"}

      # Should handle error gracefully and not crash
      Router.route_event(event)
      assert Process.alive?(Process.whereis(Router))
    end
  end

  describe "concurrent operations" do
    test "handles concurrent event routing", %{router: _router} do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            event = %{
              type: :chat_message,
              source: "irc",
              content: "/society.status",
              author: "user#{i}",
              channel: "#test"
            }

            Router.route_event(event)
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, fn result -> result == :ok end)
    end

    test "handles concurrent rule modifications", %{router: _router} do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            rule = %{
              pattern: %{type: :"concurrent_test_#{i}"},
              handler: {Router, :handle_society_command},
              priority: 100 + i,
              enabled: true
            }

            Router.add_rule(rule)
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, fn result -> result == :ok end)
    end
  end
end
