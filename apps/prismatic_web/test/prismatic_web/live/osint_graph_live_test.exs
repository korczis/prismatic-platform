defmodule PrismaticWeb.OsintGraphLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "OSINT Graph LiveView" do
    test "disconnected and connected mount", %{conn: conn} do
      {:ok, graph_live, disconnected_html} = live(conn, "/osint/graph")
      assert disconnected_html =~ "OSINT Intelligence Graph"
      assert render(graph_live) =~ "cytoscape-container"
    end

    test "displays initial graph data", %{conn: conn} do
      {:ok, _graph_live, html} = live(conn, "/osint/graph")

      # Check that the graph container is present
      assert html =~ "id=\"cytoscape-container\""
      assert html =~ "phx-hook=\"OSINTGraph\""
    end

    test "handles layout changes", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Test layout change
      result = render_click(graph_live, "layout_change", %{"layout" => "dagre"})
      assert result =~ "cytoscape-container"
    end

    test "handles node selection events", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Simulate node selection
      node_id = "entity_1"
      position = %{"x" => 100, "y" => 200}

      result =
        render_click(graph_live, "node_selected", %{
          "node_id" => node_id,
          "position" => position
        })

      # Check that the response contains the updated content
      assert result =~ "cytoscape-container"
    end

    test "handles donut actions", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Trigger donut action
      result =
        render_click(graph_live, "donut_action", %{
          "ring" => "metric",
          "action" => "risk_analysis",
          "node_id" => "entity_1"
        })

      assert result =~ "cytoscape-container"
    end

    test "handles keyboard shortcuts", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Test Escape key (clear selection)
      result =
        render_click(graph_live, "keyboard_shortcut", %{
          "key" => "Escape",
          "modifiers" => %{}
        })

      assert result =~ "cytoscape-container"
    end

    test "handles entity addition", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Add new entity
      result =
        render_click(graph_live, "add_entity", %{
          "entity" => %{
            "label" => "New Entity",
            "type" => "person",
            "position" => %{"x" => 300, "y" => 300}
          }
        })

      assert result =~ "cytoscape-container"
    end

    test "handles entity removal", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Remove entity
      result =
        render_click(graph_live, "remove_entities", %{
          "entity_ids" => ["entity_1"]
        })

      assert result =~ "cytoscape-container"
    end

    test "handles investigation route", %{conn: conn} do
      investigation_id = "test_investigation_123"
      {:ok, _graph_live, disconnected_html} = live(conn, "/osint/graph/#{investigation_id}")

      assert disconnected_html =~ "Investigation Graph: #{investigation_id}"
    end

    test "toggles performance mode", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Toggle performance mode
      result = render_click(graph_live, "toggle_performance_mode", %{})

      assert result =~ "cytoscape-container"
    end

    test "toggles accessibility mode", %{conn: conn} do
      {:ok, graph_live, _html} = live(conn, "/osint/graph")

      # Toggle accessibility mode
      result = render_click(graph_live, "toggle_accessibility", %{})

      assert result =~ "cytoscape-container"
    end
  end
end
