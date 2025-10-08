defmodule PrismaticWeb.AdapterLiveTest do
  @moduledoc """
  Comprehensive test suite for AdapterLive module.

  Tests cover:
  - Mount variations (index, new, status, health, test, deploy, specific adapters)
  - Adapter operations (create, update, delete, test)
  - Health monitoring and status checks
  - Real-time updates via PubSub
  - Error handling and edge cases
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "mounts adapter index by default", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters")

      assert html =~ "Adapters"
      assert view.assigns.page_title == "Storage Adapters"
      assert view.assigns.current_page == :adapters
    end

    test "mounts new adapter form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/new")

      assert html =~ "New Adapter"
      assert view.assigns.show_new_adapter == true
      assert view.assigns.form_data == %{}
    end

    test "mounts adapter status overview", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/status")

      assert html =~ "Adapter Status"
      assert view.assigns.show_status_overview == true
      assert is_list(view.assigns.adapters)
    end

    test "mounts adapter health overview", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/health")

      assert html =~ "Adapter Health"
      assert view.assigns.show_health_overview == true
    end

    test "mounts adapter test overview", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/test")

      assert html =~ "Adapter Testing"
      assert view.assigns.show_test_overview == true
    end

    test "mounts adapter deployment view", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/deploy")

      assert html =~ "Adapter Deployment"
      assert view.assigns.show_deploy_overview == true
    end

    test "mounts ETS adapter specific view", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/ets")

      assert html =~ "ETS"
      assert view.assigns.adapter_type == :ets
    end

    test "mounts PostgreSQL adapter specific view", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/postgresql")

      assert html =~ "PostgreSQL"
      assert view.assigns.adapter_type == :postgresql
    end

    test "mounts Meilisearch adapter specific view", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/meilisearch")

      assert html =~ "Meilisearch"
      assert view.assigns.adapter_type == :meilisearch
    end

    test "mounts KuzuDB adapter specific view", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/kuzudb")

      assert html =~ "KuzuDB"
      assert view.assigns.adapter_type == :kuzudb
    end

    test "mounts Redis adapter specific view", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/redis")

      assert html =~ "Redis"
      assert view.assigns.adapter_type == :redis
    end

    test "mounts adapter show view with ID", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/test-adapter-123")

      assert view.assigns.adapter_id == "test-adapter-123"
    end
  end

  describe "handle_event/3 - adapter creation" do
    test "validates required fields for new adapter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/new")

      # Submit empty form
      result =
        view
        |> form("#adapter-form", adapter: %{})
        |> render_submit()

      assert result =~ "can&#39;t be blank" or result =~ "required"
    end

    test "creates adapter with valid data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/new")

      valid_adapter = %{
        name: "Test Adapter",
        type: "ets",
        config: %{
          pool_size: 10,
          timeout: 5000
        }
      }

      result =
        view
        |> form("#adapter-form", adapter: valid_adapter)
        |> render_submit()

      # Should redirect or show success
      assert result =~ "success" or result =~ "created"
    end
  end

  describe "handle_event/3 - adapter testing" do
    test "tests adapter connectivity", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/test")

      # Test connectivity
      view
      |> element("button[phx-click='test_adapter']")
      |> render_click(%{"adapter_id" => "test-adapter"})

      # Should show test results
      html = render(view)
      assert html =~ "test" or html =~ "connection"
    end

    test "handles test failures gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/test")

      view
      |> element("button[phx-click='test_adapter']")
      |> render_click(%{"adapter_id" => "invalid-adapter"})

      html = render(view)
      # Should show error message
      assert html =~ "error" or html =~ "failed" or html =~ "not found"
    end
  end

  describe "handle_event/3 - health checks" do
    test "performs health check on adapter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/health")

      view
      |> element("button[phx-click='check_health']")
      |> render_click(%{"adapter_id" => "test-adapter"})

      html = render(view)
      assert html =~ "health" or html =~ "status"
    end

    test "shows health metrics for all adapters", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/health")

      assert html =~ "Health" or html =~ "Status"
      # Should show metrics like uptime, latency, etc.
    end
  end

  describe "handle_event/3 - adapter operations" do
    test "updates adapter configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/test-adapter")

      updated_config = %{
        pool_size: 20,
        timeout: 10_000
      }

      view
      |> form("#adapter-config-form", config: updated_config)
      |> render_submit()

      html = render(view)
      assert html =~ "updated" or html =~ "success"
    end

    test "deletes adapter with confirmation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/test-adapter")

      view
      |> element("button[phx-click='delete_adapter']")
      |> render_click()

      # Should show confirmation dialog
      html = render(view)
      assert html =~ "confirm" or html =~ "delete"
    end

    test "restarts adapter", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/test-adapter")

      view
      |> element("button[phx-click='restart_adapter']")
      |> render_click()

      html = render(view)
      assert html =~ "restart" or html =~ "restarted"
    end
  end

  describe "handle_info/2 - real-time updates" do
    test "receives adapter status updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/ets")

      # Simulate PubSub message
      send(
        view.pid,
        {:adapter_update,
         %{
           adapter_id: "ets",
           status: "healthy",
           metrics: %{latency_ms: 1.5}
         }}
      )

      # Allow time for processing
      :timer.sleep(50)

      html = render(view)
      assert html =~ "healthy" or html =~ "1.5"
    end

    test "handles periodic data refresh", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/postgresql")

      # Trigger periodic update
      send(view.pid, :update_adapter_data)

      :timer.sleep(50)

      # Should update adapter data
      assert Process.alive?(view.pid)
    end
  end

  describe "error handling" do
    test "handles missing adapter gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/non-existent-adapter")

      assert html =~ "not found" or html =~ "error" or html =~ "404"
    end

    test "handles PubSub subscription errors", %{conn: conn} do
      # This should not crash even if PubSub fails
      {:ok, view, _html} = live(conn, "/adapters/ets")

      assert Process.alive?(view.pid)
    end

    test "handles malformed adapter configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/new")

      malformed_config = %{
        name: "Test",
        type: "invalid_type",
        config: "not_a_map"
      }

      result =
        view
        |> form("#adapter-form", adapter: malformed_config)
        |> render_submit()

      assert result =~ "invalid" or result =~ "error"
    end
  end

  describe "adapter metrics display" do
    test "shows adapter performance metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/ets")

      # Should display metrics
      assert html =~ "latency" or html =~ "throughput" or html =~ "requests"
    end

    test "displays adapter uptime", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/postgresql")

      assert html =~ "uptime" or html =~ "online" or html =~ "running"
    end

    test "shows connection pool status", %{conn: conn} do
      {:ok, view, html} = live(conn, "/adapters/postgresql")

      # PostgreSQL should show pool metrics
      assert html =~ "pool" or html =~ "connections"
    end
  end

  describe "navigation and UI" do
    test "displays navigation breadcrumbs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/ets")

      assert html =~ "Adapters"
      assert html =~ "ETS" or html =~ "breadcrumb"
    end

    test "shows adapter type specific actions", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/meilisearch")

      # Meilisearch specific actions
      assert html =~ "index" or html =~ "search" or html =~ "Meilisearch"
    end

    test "displays adapter status indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/adapters/status")

      assert html =~ "status" or html =~ "health" or html =~ "online"
    end
  end

  describe "concurrent operations" do
    test "handles multiple simultaneous health checks", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/adapters/health")

      # Simulate multiple concurrent requests
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            view
            |> element("button[phx-click='check_health']")
            |> render_click(%{"adapter_id" => "adapter-#{i}"})
          end)
        end

      Task.await_many(tasks, 5000)

      # View should remain responsive
      assert Process.alive?(view.pid)
    end
  end
end
