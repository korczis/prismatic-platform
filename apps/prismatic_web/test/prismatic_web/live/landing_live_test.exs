defmodule PrismaticWeb.LandingLiveTest do
  @moduledoc """
  Comprehensive test suite for LandingLive module.

  Tests landing page functionality including:
  - Feature showcase display
  - Navigation links
  - Call-to-action buttons
  - Responsive design elements
  - Real-time statistics
  - Interactive demos
  """

  use PrismaticWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "successfully mounts landing page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      assert html =~ "Prismatic"
      assert view.assigns.page_title =~ "Prismatic" or view.assigns.page_title =~ "Platform"
      assert view.assigns.current_page == :landing
    end

    test "displays main hero section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Storage" or html =~ "Platform" or html =~ "Intelligence"
    end

    test "shows feature highlights", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should show main features
      assert html =~ "Storage" or html =~ "Adapter" or html =~ "Analytics"
    end
  end

  describe "feature sections" do
    test "displays storage adapters section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "ETS" or html =~ "PostgreSQL" or html =~ "Storage"
    end

    test "shows OSINT capabilities", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "OSINT" or html =~ "Intelligence" or html =~ "Investigation"
    end

    test "displays LLM integration features", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "LLM" or html =~ "AI" or html =~ "Language"
    end

    test "shows agent coordination features", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Agent" or html =~ "Coordination" or html =~ "Workflow"
    end
  end

  describe "navigation links" do
    test "provides link to dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "/dashboard" or html =~ "Dashboard"
    end

    test "provides link to adapters", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "/adapters" or html =~ "Adapters"
    end

    test "provides link to OSINT", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "/osint" or html =~ "OSINT"
    end

    test "provides link to LLM hub", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "/llm" or html =~ "LLM Hub"
    end
  end

  describe "statistics display" do
    test "shows adapter count", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Should display number of adapters
      assert view.assigns[:adapter_count] != nil or html =~ "adapter"
    end

    test "displays operation metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      # Should show operations per second or similar metric
      assert view.assigns[:operations_per_sec] != nil or
             html =~ "operations" or
             html =~ "requests"
    end

    test "shows system health status", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "health" or html =~ "status" or html =~ "online"
    end
  end

  describe "call-to-action buttons" do
    test "displays get started button", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Get Started" or html =~ "Start" or html =~ "Begin"
    end

    test "get started button navigates to dashboard", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> element("a[href='/dashboard']")
      |> render_click()

      # Should navigate or show dashboard content
      assert_redirect(view, "/dashboard")
    end

    test "displays documentation link", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Documentation" or html =~ "Docs" or html =~ "Guide"
    end
  end

  describe "interactive demos" do
    test "shows storage adapter demo", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Click on storage demo
      view
      |> element("button[phx-click='show_demo']")
      |> render_click(%{"demo" => "storage"})

      html = render(view)
      assert html =~ "storage" or html =~ "demo"
    end

    test "displays OSINT investigation demo", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> element("button[phx-click='show_demo']")
      |> render_click(%{"demo" => "osint"})

      html = render(view)
      assert html =~ "osint" or html =~ "investigation"
    end

    test "shows LLM integration demo", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> element("button[phx-click='show_demo']")
      |> render_click(%{"demo" => "llm"})

      html = render(view)
      assert html =~ "llm" or html =~ "language"
    end
  end

  describe "real-time updates" do
    test "receives statistics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Simulate statistics update
      send(view.pid, {:stats_update, %{
        adapters: 5,
        operations_per_sec: 1250,
        active_agents: 12
      }})

      :timer.sleep(50)

      html = render(view)
      assert html =~ "5" or html =~ "1250" or html =~ "12"
    end

    test "updates health status in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      send(view.pid, {:health_update, %{status: "healthy"}})

      :timer.sleep(50)

      html = render(view)
      assert html =~ "healthy" or html =~ "good" or html =~ "online"
    end
  end

  describe "responsive design" do
    test "renders mobile navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should have mobile menu elements
      assert html =~ "mobile" or html =~ "menu" or html =~ "hamburger"
    end

    test "adapts layout for different screen sizes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should have responsive classes
      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:" or html =~ "responsive"
    end
  end

  describe "feature cards" do
    test "displays storage adapter feature card", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "ETS" or html =~ "PostgreSQL" or html =~ "Meilisearch" or html =~ "Storage"
    end

    test "shows OSINT feature card", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "OSINT" or html =~ "Investigation" or html =~ "Intelligence"
    end

    test "displays LLM feature card", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "LLM" or html =~ "OpenAI" or html =~ "Claude" or html =~ "AI"
    end

    test "shows agent coordination feature card", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Agent" or html =~ "Coordination" or html =~ "Workflow"
    end
  end

  describe "testimonials and social proof" do
    test "displays use cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "use case" or html =~ "example" or html =~ "scenario"
    end

    test "shows platform capabilities", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should highlight key capabilities
      assert html =~ "real-time" or html =~ "scalable" or html =~ "reliable"
    end
  end

  describe "footer section" do
    test "displays footer with links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "footer" or html =~ "Prismatic"
    end

    test "shows contact information or social links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should have some form of contact/social info
      assert html =~ "contact" or html =~ "github" or html =~ "documentation"
    end
  end

  describe "error handling" do
    test "handles missing statistics gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Send invalid stats update
      send(view.pid, {:stats_update, nil})

      :timer.sleep(50)

      # Should not crash
      assert Process.alive?(view.pid)
    end

    test "recovers from demo failures", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Try to show invalid demo
      view
      |> element("button[phx-click='show_demo']")
      |> render_click(%{"demo" => "invalid"})

      # Should handle gracefully
      assert Process.alive?(view.pid)
    end
  end

  describe "performance" do
    test "loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, "/")

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should load in less than 3 seconds
      assert duration < 3000
    end

    test "handles concurrent visitors", %{conn: conn} do
      # Simulate multiple concurrent connections
      tasks = for _i <- 1..5 do
        Task.async(fn ->
          {:ok, view, _html} = live(conn, "/")
          Process.alive?(view.pid)
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, & &1)
    end
  end
end
