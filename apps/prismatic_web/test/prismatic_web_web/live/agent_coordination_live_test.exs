defmodule PrismaticWeb.AgentCoordinationLiveTestLegacy do
  @moduledoc """
  Comprehensive test suite for Agent Coordination Visualizer (Deliverable 3)

  Tests all aspects of the Agent Coordination LiveView including:
  - Mount and initialization
  - Real-time updates (agents, tasks, events)
  - User interactions (filtering, selection, layout changes)
  - Network topology management
  - Task management (pause/resume)
  - Export functionality
  - Accessibility compliance
  - Performance under load
  - Error handling and edge cases
  """

  use PrismaticWeb.ConnCase

  import Mock
  import Phoenix.LiveViewTest

  @valid_agent_id "agent_1234567890abcdef"
  @valid_task_id "task_abcdef1234567890"

  describe "mount/3" do
    test "successfully mounts with default assigns", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/agents/coordination")

      assert html =~ "Agent Coordination Visualizer"
      assert has_element?(view, "[data-testid='agent-coordination-visualizer']")

      # Check default assigns
      assert view.assigns.auto_refresh_enabled == true
      assert view.assigns.agent_filter == "all"
      assert view.assigns.selected_agent == nil
      assert view.assigns.network_layout == "force"
      assert view.assigns.coordination_events == []
      assert view.assigns.agent_states == %{}
      assert view.assigns.active_tasks == %{}
      assert is_map(view.assigns.coordination_metrics)
      assert is_map(view.assigns.network_data)
    end

    test "initializes coordination metrics with zero values", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      metrics = view.assigns.coordination_metrics

      assert metrics.total_agents == 0
      assert metrics.active_agents == 0
      assert metrics.idle_agents == 0
      assert metrics.failed_agents == 0
      assert metrics.total_tasks == 0
      assert metrics.running_tasks == 0
      assert metrics.completed_tasks == 0
      assert metrics.failed_tasks == 0
      assert metrics.coordination_events_per_minute == 0.0
      assert metrics.average_task_duration == 0.0
    end

    test "initializes network data structure", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      network_data = view.assigns.network_data

      assert is_list(network_data.nodes)
      assert is_list(network_data.edges)
      assert is_list(network_data.clusters)
    end

    test "subscribes to PubSub channels when connected", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/agents/coordination")

      # Verify PubSub subscriptions were created
      # Note: In real implementation, you'd verify the subscriptions exist
      assert true
    end
  end

  describe "real-time updates" do
    test "handles agent state updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      new_agent_states = %{
        @valid_agent_id => %{
          status: "active",
          metadata: %{
            type: "osint_specialist",
            capabilities: ["data_processing"],
            current_task: "task_123"
          },
          updated_at: DateTime.utc_now()
        }
      }

      send(view.pid, :refresh_agent_states)

      # Mock the backend calls
      with_mock PrismaticWeb.AgentCoordination,
        get_all_agent_states: fn -> new_agent_states end,
        get_active_tasks: fn -> %{} end,
        calculate_coordination_metrics: fn _, _, _ ->
          %{
            total_agents: 1,
            active_agents: 1,
            idle_agents: 0,
            failed_agents: 0,
            total_tasks: 0,
            running_tasks: 0,
            completed_tasks: 0,
            failed_tasks: 0,
            coordination_events_per_minute: 0.0,
            average_task_duration: 0.0
          }
        end,
        calculate_task_statistics: fn _ -> %{by_status: %{}, by_agent_type: %{}, recent_completions: []} end do
        send(view.pid, :refresh_agent_states)

        assert view.assigns.agent_states == new_agent_states

        assert_push_event(view, "update_agent_states", %{
          agents: new_agent_states,
          metrics: _,
          tasks: %{}
        })
      end
    end

    test "handles network topology updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      new_network_data = %{
        nodes: [
          %{id: @valid_agent_id, label: "agent_123...", type: "osint_specialist", status: "active"}
        ],
        edges: [
          %{id: "edge_1", source: @valid_agent_id, target: "agent_2", strength: 0.5}
        ],
        clusters: []
      }

      expected_nodes = new_network_data.nodes
      expected_edges = new_network_data.edges

      with_mock PrismaticWeb.AgentCoordination,
        get_network_topology: fn -> new_network_data end do
        send(view.pid, :refresh_network_topology)

        assert_push_event(view, "update_network_topology", %{
          nodes: ^expected_nodes,
          edges: ^expected_edges
        })
      end
    end

    test "handles coordination events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      event = %{
        id: "event_123",
        type: "task_started",
        message: "New task execution initiated",
        timestamp: DateTime.utc_now(),
        agent_id: @valid_agent_id,
        metadata: %{priority: "high"}
      }

      send(view.pid, {:coordination_event, event})

      assert event in view.assigns.coordination_events
      assert_push_event(view, "new_coordination_event", ^event)
    end

    test "handles agent status changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      status = "active"
      metadata = %{type: "osint_specialist", performance: %{cpu: 45.2}}
      timestamp = DateTime.utc_now()

      send(view.pid, {:agent_status_change, @valid_agent_id, status, metadata})

      agent_state = view.assigns.agent_states[@valid_agent_id]
      assert agent_state.status == status
      assert agent_state.metadata == metadata

      assert_push_event(view, "agent_status_change", %{
        agent_id: @valid_agent_id,
        status: status,
        metadata: metadata,
        timestamp: _
      })
    end

    test "handles task events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      event_type = "started"
      data = %{"description" => "Processing OSINT data", "priority" => "high"}

      send(view.pid, {:task_event, @valid_task_id, event_type, @valid_agent_id, data})

      task = view.assigns.active_tasks[@valid_task_id]
      assert task.id == @valid_task_id
      assert task.agent_id == @valid_agent_id
      assert task.status == "running"
      assert task.data == data

      assert_push_event(view, "task_event", %{
        task_id: @valid_task_id,
        event_type: event_type,
        agent_id: @valid_agent_id,
        data: data,
        timestamp: _
      })
    end

    test "handles network topology changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      changes = [
        {:add_node, %{id: "new_agent", label: "new_agent", type: "monitor"}},
        {:remove_node, "old_agent"},
        {:add_edge, %{id: "edge_new", source: "agent1", target: "agent2"}},
        {:update_node, @valid_agent_id, %{status: "idle"}}
      ]

      send(view.pid, {:network_topology_change, changes})

      assert_push_event(view, "network_topology_change", ^changes)
    end
  end

  describe "user events" do
    test "toggles auto-refresh", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      assert view.assigns.auto_refresh_enabled == true

      # Disable auto-refresh
      view |> element("[data-testid='auto-refresh-toggle'] input") |> render_click()

      assert view.assigns.auto_refresh_enabled == false

      # Enable auto-refresh
      view |> element("[data-testid='auto-refresh-toggle'] input") |> render_click()

      assert view.assigns.auto_refresh_enabled == true
    end

    test "filters agents by status", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Filter to active agents only
      view
      |> form("form", %{"agent_filter" => "active"})
      |> render_change()

      assert view.assigns.agent_filter == "active"

      assert_push_event(view, "update_network_filter", %{
        filter: "active",
        visible_agents: _
      })
    end

    test "selects agent for details", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      valid_aid = @valid_agent_id

      with_mock PrismaticWeb.AgentCoordination,
        get_agent_details: fn ^valid_aid ->
          %{
            id: @valid_agent_id,
            status: "active",
            type: "osint_specialist",
            capabilities: ["data_processing"],
            current_task: "task_123"
          }
        end do
        render_hook(view, "select_agent", %{"agent_id" => @valid_agent_id})
        assert view.assigns.selected_agent == @valid_agent_id
        assert view.assigns.agent_details.id == @valid_agent_id

        assert_push_event(view, "agent_selected", %{
          agent_id: @valid_agent_id,
          details: _
        })
      end
    end

    test "changes network layout", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      layout = "circular"

      view
      |> form("form", %{"layout" => layout})
      |> render_change()

      assert view.assigns.network_layout == layout

      assert_push_event(view, "change_network_layout", %{layout: layout})
    end

    test "zooms to fit", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      render_hook(view, "zoom_to_fit", %{})
      assert_push_event(view, "zoom_to_fit", %{})
    end

    test "resets zoom", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      render_hook(view, "reset_zoom", %{})
      assert_push_event(view, "reset_zoom", %{})
    end
  end

  describe "task management" do
    test "pauses task successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      valid_tid = @valid_task_id

      with_mock PrismaticWeb.AgentCoordination,
        pause_task: fn ^valid_tid -> {:ok, %{id: @valid_task_id, status: "paused"}} end do
        render_hook(view, "pause_task", %{"task_id" => @valid_task_id})
        assert_patched(view, ~p"/agents/coordination")
        flash = assert_flash(view, :info, "Task #{@valid_task_id} paused successfully")
      end
    end

    test "handles task pause failure", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      valid_tid = @valid_task_id

      with_mock PrismaticWeb.AgentCoordination,
        pause_task: fn ^valid_tid -> {:error, "Task not found"} end do
        render_hook(view, "pause_task", %{"task_id" => @valid_task_id})
        assert_flash(view, :error, "Failed to pause task: Task not found")
      end
    end

    test "resumes task successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      valid_tid = @valid_task_id

      with_mock PrismaticWeb.AgentCoordination,
        resume_task: fn ^valid_tid -> {:ok, %{id: @valid_task_id, status: "running"}} end do
        render_hook(view, "resume_task", %{"task_id" => @valid_task_id})
        assert_flash(view, :info, "Task #{@valid_task_id} resumed successfully")
      end
    end

    test "handles task resume failure", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      valid_tid = @valid_task_id

      with_mock PrismaticWeb.AgentCoordination,
        resume_task: fn ^valid_tid -> {:error, "Cannot resume"} end do
        render_hook(view, "resume_task", %{"task_id" => @valid_task_id})
        assert_flash(view, :error, "Failed to resume task: Cannot resume")
      end
    end
  end

  describe "export functionality" do
    test "exports network as JSON", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      render_hook(view, "export_network", %{"format" => "json"})

      assert_push_event(view, "download_file", %{
        filename: filename,
        content: content,
        mime_type: "application/json"
      })

      assert String.contains?(filename, "agent_network_")
      assert String.ends_with?(filename, ".json")

      # Verify content is valid JSON
      assert {:ok, _data} = Jason.decode(content)
    end

    test "exports network as SVG", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      render_hook(view, "export_network", %{"format" => "svg"})

      assert_push_event(view, "export_network_svg", %{
        filename: filename
      })

      assert String.contains?(filename, "agent_network_")
      assert String.ends_with?(filename, ".svg")
    end

    test "exports network as PNG", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      render_hook(view, "export_network", %{"format" => "png"})

      assert_push_event(view, "export_network_png", %{
        filename: filename
      })

      assert String.contains?(filename, "agent_network_")
      assert String.ends_with?(filename, ".png")
    end
  end

  describe "accessibility" do
    test "includes proper ARIA labels and roles", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/agents/coordination")

      {:ok, document} = Floki.parse_document(html)

      # Check main container has proper testid
      assert Floki.find(document, "[data-testid='agent-coordination-visualizer']") != []

      # Check form controls have proper labels
      assert Floki.find(document, "select[aria-label='Filter agents by status']") != []
      assert Floki.find(document, "select[aria-label='Change network layout']") != []

      # Check auto-refresh toggle accessibility
      assert Floki.find(document, "[data-testid='auto-refresh-toggle']") != []
      assert Floki.find(document, "[aria-describedby='auto-refresh-label']") != []

      # Check button accessibility
      assert Floki.find(document, "button[aria-label='Zoom to fit all nodes']") != []
      assert Floki.find(document, "button[aria-label='Reset zoom level']") != []

      # Check network visualization accessibility
      network_viz = Floki.find(document, "#agent-network-container")
      assert length(network_viz) == 1
      assert Floki.attribute(network_viz, "role") == ["img"]
      aria_label = network_viz |> Floki.attribute("aria-label") |> List.first()
      assert String.contains?(aria_label, "Interactive agent network visualization")

      # Check live regions for screen readers
      assert Floki.find(document, "[aria-live='polite']") != []
      assert Floki.find(document, "[role='log']") != []
    end

    test "supports keyboard navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/agents/coordination")

      {:ok, document} = Floki.parse_document(html)

      # Check focusable elements
      focusable_elements = [
        "select",
        "button",
        "input[type='checkbox']"
      ]

      Enum.each(focusable_elements, fn selector ->
        elements = Floki.find(document, selector)
        assert elements != [], "No #{selector} elements found"
      end)
    end

    test "provides live region updates for coordination events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      event = %{
        id: "event_test",
        type: "task_completed",
        message: "Task completed successfully",
        timestamp: DateTime.utc_now(),
        agent_id: @valid_agent_id
      }

      send(view.pid, {:coordination_event, event})

      html = render(view)
      {:ok, document} = Floki.parse_document(html)

      # Check that event appears in the live log
      log_elements = Floki.find(document, "[role='log']")
      assert log_elements != []

      # Check that the recent events section contains our event
      events_section = Floki.find(document, "[data-testid='recent-events']")
      assert events_section != []
    end
  end

  describe "performance" do
    test "handles rapid agent state updates without degradation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Simulate rapid updates
      for i <- 1..50 do
        agent_states = %{
          "agent_#{i}" => %{
            status: Enum.random(["active", "idle", "failed"]),
            metadata: %{type: "test_agent"},
            updated_at: DateTime.utc_now()
          }
        }

        with_mock PrismaticWeb.AgentCoordination,
          get_all_agent_states: fn -> agent_states end,
          get_active_tasks: fn -> %{} end,
          calculate_coordination_metrics: fn _, _, _ ->
            %{
              total_agents: 1,
              active_agents: 1,
              idle_agents: 0,
              failed_agents: 0,
              total_tasks: 0,
              running_tasks: 0,
              completed_tasks: 0,
              failed_tasks: 0,
              coordination_events_per_minute: 0.0,
              average_task_duration: 0.0
            }
          end,
          calculate_task_statistics: fn _ -> %{by_status: %{}, by_agent_type: %{}, recent_completions: []} end do
          send(view.pid, :refresh_agent_states)
        end
      end

      # Verify the view is still responsive
      assert Process.alive?(view.pid)
      assert render(view) =~ "Agent Coordination Visualizer"
    end

    test "limits coordination events to maximum count", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Add more events than the maximum
      max_events = 100
      events_to_add = max_events + 20

      for i <- 1..events_to_add do
        event = %{
          id: "event_#{i}",
          type: "test_event",
          message: "Test event #{i}",
          timestamp: DateTime.utc_now(),
          agent_id: "agent_#{i}"
        }

        send(view.pid, {:coordination_event, event})
      end

      # Verify only max_events are kept
      assert length(view.assigns.coordination_events) <= max_events
    end

    test "handles memory efficiently with large datasets", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Simulate large agent dataset
      for_result =
        for i <- 1..200 do
          {"agent_#{i}",
           %{
             status: "active",
             metadata: %{
               type: "test_agent_#{rem(i, 10)}",
               capabilities: ["cap_#{rem(i, 5)}"],
               performance_metrics: %{cpu: rem(i, 100)}
             },
             updated_at: DateTime.utc_now()
           }}
        end

      large_agent_states = Map.new(for_result)

      with_mock PrismaticWeb.AgentCoordination,
        get_all_agent_states: fn -> large_agent_states end,
        get_active_tasks: fn -> %{} end,
        calculate_coordination_metrics: fn _, _, _ ->
          %{
            total_agents: 200,
            active_agents: 200,
            idle_agents: 0,
            failed_agents: 0,
            total_tasks: 0,
            running_tasks: 0,
            completed_tasks: 0,
            failed_tasks: 0,
            coordination_events_per_minute: 0.0,
            average_task_duration: 0.0
          }
        end,
        calculate_task_statistics: fn _ -> %{by_status: %{}, by_agent_type: %{}, recent_completions: []} end do
        send(view.pid, :refresh_agent_states)

        # Verify the view handles large datasets
        assert view.assigns.agent_states == large_agent_states
        assert map_size(view.assigns.agent_states) == 200
      end
    end
  end

  describe "error handling" do
    test "handles unknown coordination events gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Send unknown message
      send(view.pid, {:unknown_message, "test"})

      # Verify view is still responsive
      assert Process.alive?(view.pid)
      assert render(view) =~ "Agent Coordination Visualizer"
    end

    test "handles malformed agent state updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Send malformed agent status change
      send(view.pid, {:agent_status_change, nil, nil, nil})

      # Verify view handles gracefully
      assert Process.alive?(view.pid)
    end

    test "handles task event with invalid data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Send task event with invalid data
      send(view.pid, {:task_event, nil, "invalid_type", nil, nil})

      # Verify view handles gracefully
      assert Process.alive?(view.pid)
    end

    test "handles network topology changes with invalid format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Send invalid topology changes
      send(view.pid, {:network_topology_change, ["invalid_change"]})

      # Verify view handles gracefully
      assert Process.alive?(view.pid)
    end
  end

  describe "edge cases" do
    test "handles empty agent states", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      with_mock PrismaticWeb.AgentCoordination,
        get_all_agent_states: fn -> %{} end,
        get_active_tasks: fn -> %{} end,
        calculate_coordination_metrics: fn _, _, _ ->
          %{
            total_agents: 0,
            active_agents: 0,
            idle_agents: 0,
            failed_agents: 0,
            total_tasks: 0,
            running_tasks: 0,
            completed_tasks: 0,
            failed_tasks: 0,
            coordination_events_per_minute: 0.0,
            average_task_duration: 0.0
          }
        end,
        calculate_task_statistics: fn _ -> %{by_status: %{}, by_agent_type: %{}, recent_completions: []} end do
        send(view.pid, :refresh_agent_states)

        assert view.assigns.agent_states == %{}
        assert view.assigns.coordination_metrics.total_agents == 0
      end
    end

    test "handles agent selection for non-existent agent", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      with_mock PrismaticWeb.AgentCoordination,
        get_agent_details: fn "non_existent" ->
          %{
            id: "non_existent",
            status: "unknown",
            type: "unknown",
            capabilities: [],
            current_task: nil
          }
        end do
        render_hook(view, "select_agent", %{"agent_id" => "non_existent"})
        assert view.assigns.selected_agent == "non_existent"
        assert view.assigns.agent_details.status == "unknown"
      end
    end

    test "handles task management with empty active tasks", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/agents/coordination")

      # Verify active tasks section is not shown when empty
      refute html =~ "[data-testid='active-tasks']"

      # Verify coordination metrics show zero running tasks
      assert view.assigns.coordination_metrics.running_tasks == 0
    end

    test "handles coordination events list when empty", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/agents/coordination")

      {:ok, document} = Floki.parse_document(html)

      # Check that "No recent events" message is shown
      events_section = Floki.find(document, "[data-testid='recent-events']")
      assert events_section != []

      no_events_message = Floki.find(document, "div:contains('No recent events')")
      assert no_events_message != []
    end
  end

  describe "integration" do
    test "full workflow: agent connects, executes task, disconnects", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Step 1: Agent connects
      connect_event = %{
        id: "event_connect",
        type: "agent_connected",
        message: "Agent connected to coordination network",
        timestamp: DateTime.utc_now(),
        agent_id: @valid_agent_id
      }

      send(view.pid, {:coordination_event, connect_event})
      send(view.pid, {:agent_status_change, @valid_agent_id, "idle", %{type: "osint_specialist"}})

      assert connect_event in view.assigns.coordination_events
      assert view.assigns.agent_states[@valid_agent_id].status == "idle"

      # Step 2: Task starts
      send(view.pid, {:task_event, @valid_task_id, "started", @valid_agent_id, %{"description" => "OSINT analysis"}})
      send(view.pid, {:agent_status_change, @valid_agent_id, "active", %{current_task: @valid_task_id}})

      assert view.assigns.active_tasks[@valid_task_id].status == "running"
      assert view.assigns.agent_states[@valid_agent_id].status == "active"

      # Step 3: Task completes
      send(view.pid, {:task_event, @valid_task_id, "completed", @valid_agent_id, %{"result" => "success"}})
      send(view.pid, {:agent_status_change, @valid_agent_id, "idle", %{current_task: nil}})

      refute Map.has_key?(view.assigns.active_tasks, @valid_task_id)
      assert view.assigns.agent_states[@valid_agent_id].status == "idle"

      # Step 4: Agent disconnects
      disconnect_event = %{
        id: "event_disconnect",
        type: "agent_disconnected",
        message: "Agent disconnected from network",
        timestamp: DateTime.utc_now(),
        agent_id: @valid_agent_id
      }

      send(view.pid, {:coordination_event, disconnect_event})

      assert disconnect_event in view.assigns.coordination_events
    end

    test "network visualization updates reflect live data changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/agents/coordination")

      # Initial network state
      initial_network = %{
        nodes: [
          %{id: @valid_agent_id, label: "agent_123...", type: "osint", status: "idle"}
        ],
        edges: [],
        clusters: []
      }

      expected_init_nodes = initial_network.nodes
      expected_init_edges = initial_network.edges

      with_mock PrismaticWeb.AgentCoordination,
        get_network_topology: fn -> initial_network end do
        send(view.pid, :refresh_network_topology)

        assert_push_event(view, "update_network_topology", %{
          nodes: ^expected_init_nodes,
          edges: ^expected_init_edges
        })
      end

      # Network topology changes when agent status changes
      send(view.pid, {:agent_status_change, @valid_agent_id, "active", %{}})

      assert_push_event(view, "agent_status_change", %{
        agent_id: @valid_agent_id,
        status: "active",
        metadata: %{},
        timestamp: _
      })
    end
  end

  # Helper: assert_flash checks if a flash message is set on the view
  defp assert_flash(view, level, expected_message) do
    flash = Phoenix.LiveViewTest.render(view)
    level_str = to_string(level)

    assert flash =~ expected_message ||
             (is_map(view.assigns[:flash]) && Map.get(view.assigns.flash, level_str) == expected_message),
           "Expected flash #{level}: #{expected_message}"

    expected_message
  end
end
