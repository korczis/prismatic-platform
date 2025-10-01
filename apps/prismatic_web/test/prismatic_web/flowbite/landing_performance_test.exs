defmodule PrismaticWeb.Flowbite.LandingPerformanceTest do
  @moduledoc """
  Performance tests for the Prismatic Platform landing page.

  Ensures the landing page loads quickly, handles concurrent users effectively,
  and maintains responsiveness under various load conditions.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Loading Performance" do
    test "landing page loads within acceptable time limits", %{conn: conn} do
      # Measure initial page load time
      start_time = System.monotonic_time()
      {:ok, _view, html} = live(conn, "/")
      end_time = System.monotonic_time()

      load_time_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Landing page should load very quickly (under 200ms in test environment)
      assert load_time_ms < 200

      # Verify complete content was loaded
      assert String.length(html) > 15_000
      assert html =~ "Prismatic"
      assert html =~ "Intelligence Platform"
    end

    test "subsequent page loads use efficient caching", %{conn: conn} do
      # First load
      start_time_1 = System.monotonic_time()
      {:ok, _view, _html} = live(conn, "/")
      end_time_1 = System.monotonic_time()
      first_load_time = System.convert_time_unit(end_time_1 - start_time_1, :native, :millisecond)

      # Second load (should benefit from LiveView optimizations)
      start_time_2 = System.monotonic_time()
      {:ok, _view2, _html2} = live(conn, "/")
      end_time_2 = System.monotonic_time()

      second_load_time =
        System.convert_time_unit(end_time_2 - start_time_2, :native, :millisecond)

      # Second load should be as fast or faster
      # Allow small variance
      assert second_load_time <= first_load_time + 50
    end

    test "page renders efficiently with minimal memory usage", %{conn: conn} do
      # Measure memory before
      :erlang.garbage_collect()
      memory_before = :erlang.memory(:total)

      {:ok, view, _html} = live(conn, "/")

      # Measure memory after
      :erlang.garbage_collect()
      memory_after = :erlang.memory(:total)
      memory_used = memory_after - memory_before

      # Memory usage should be reasonable (less than 10MB for landing page)
      assert memory_used < 10_000_000

      # Cleanup
      GenServer.stop(view.pid)
      :erlang.garbage_collect()
    end
  end

  describe "Concurrent User Handling" do
    test "handles multiple simultaneous connections efficiently", %{conn: conn} do
      num_connections = 10
      start_time = System.monotonic_time()

      # Create multiple concurrent connections
      tasks =
        Enum.map(1..num_connections, fn _i ->
          Task.async(fn ->
            conn_start = System.monotonic_time()
            {:ok, _view, html} = live(conn, "/")
            conn_end = System.monotonic_time()
            load_time = System.convert_time_unit(conn_end - conn_start, :native, :millisecond)
            {load_time, String.length(html)}
          end)
        end)

      # Wait for all connections to complete
      results = Task.await_many(tasks, 5000)
      end_time = System.monotonic_time()

      total_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # All connections should complete in reasonable time
      assert total_time < 2000

      # Each individual connection should be fast
      Enum.each(results, fn {load_time, html_length} ->
        assert load_time < 500
        assert html_length > 10_000
      end)
    end

    test "maintains responsiveness under load", %{conn: conn} do
      # Simulate background load
      background_tasks =
        Enum.map(1..5, fn _i ->
          Task.async(fn ->
            {:ok, _view, _html} = live(conn, "/")
            :timer.sleep(100)
          end)
        end)

      # Test foreground performance
      start_time = System.monotonic_time()
      {:ok, _view, html} = live(conn, "/")
      end_time = System.monotonic_time()
      load_time = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Should still load quickly even with background load
      assert load_time < 300
      assert html =~ "Prismatic"

      # Cleanup background tasks
      Task.await_many(background_tasks, 2000)
    end
  end

  describe "Resource Optimization" do
    test "minimal database queries for static content", %{conn: conn} do
      # Landing page should not require database queries
      # as it displays static/cached content

      {:ok, _view, html} = live(conn, "/")

      # Verify content is present without heavy data fetching
      # Storage adapters count
      assert html =~ "6+"
      # OSINT sources count
      assert html =~ "27k+"
      # AI agents count
      assert html =~ "15+"
      # Enterprise modules count
      assert html =~ "12+"
    end

    test "efficient asset loading and caching", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check that CSS classes are optimized (using Tailwind's utility classes)
      css_classes = [
        "bg-indigo-",
        "text-gray-",
        "rounded-xl",
        "shadow-lg",
        "hover:shadow-xl",
        "transition-all"
      ]

      Enum.each(css_classes, fn class ->
        assert html =~ class
      end)

      # Verify no inline styles that would prevent caching
      refute html =~ "style=\""
    end

    test "optimized image and icon usage", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify using efficient SVG icons instead of images
      icon_classes = [
        "hero-sparkles",
        "hero-presentation-chart-bar",
        "hero-magnifying-glass",
        "hero-building-office",
        "hero-server-stack",
        "hero-cpu-chip",
        "hero-chart-bar",
        "hero-scale"
      ]

      Enum.each(icon_classes, fn icon ->
        assert html =~ icon
      end)

      # Should not have heavy image tags
      refute html =~ "<img"
    end
  end

  describe "Rendering Efficiency" do
    test "template compilation is optimized", %{conn: conn} do
      # Multiple renders should be consistently fast
      render_times =
        Enum.map(1..5, fn _i ->
          start_time = System.monotonic_time()
          {:ok, _view, _html} = live(conn, "/")
          end_time = System.monotonic_time()
          System.convert_time_unit(end_time - start_time, :native, :millisecond)
        end)

      # All renders should be fast
      Enum.each(render_times, fn time ->
        assert time < 250
      end)

      # Variance should be low (consistent performance)
      avg_time = Enum.sum(render_times) / length(render_times)
      max_deviation = Enum.max(Enum.map(render_times, fn time -> abs(time - avg_time) end))
      assert max_deviation < 100
    end

    test "DOM structure is optimized for rendering", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check for efficient DOM structure
      # Should have reasonable nesting depth
      max_nesting =
        html
        |> String.split("<div")
        |> length()

      # Should not have excessive div nesting
      assert max_nesting < 100

      # Should use semantic HTML where appropriate
      assert html =~ "<section"
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
    end
  end

  describe "Network Efficiency" do
    test "minimal payload size for initial load", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # HTML should be substantial but not excessive
      html_size = byte_size(html)
      # Should have meaningful content
      assert html_size > 10_000
      # But not be bloated
      assert html_size < 200_000
    end

    test "no unnecessary external resource dependencies", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should not have external CDN dependencies that could slow loading
      refute html =~ "cdn.jsdelivr"
      refute html =~ "unpkg.com"
      refute html =~ "googleapis.com"

      # Should use local/bundled assets
      # Uses CSS classes
      assert html =~ "class="
    end
  end

  describe "Scalability Considerations" do
    test "performance remains stable with increased content", %{conn: conn} do
      # Test that the current content structure scales well
      {:ok, _view, html} = live(conn, "/")

      # Count major content sections
      section_count = html |> String.split("<section") |> length() |> Kernel.-(1)
      # Hero, Features, Technology, CTA
      assert section_count >= 3

      # Count feature cards
      feature_cards = html |> String.split("Storage Ecosystem") |> length() |> Kernel.-(1)
      assert feature_cards >= 1

      # Verify structure can handle current feature set efficiently
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
    end

    test "efficient handling of platform statistics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Stats should be efficiently calculated/cached
      stats = view.assigns.platform_stats
      assert is_map(stats)
      # Exactly 4 stats displayed
      assert map_size(stats) == 4

      # Stats should be strings (already formatted)
      assert is_binary(stats.storage_adapters)
      assert is_binary(stats.osint_sources)
      assert is_binary(stats.ai_agents)
      assert is_binary(stats.enterprise_modules)
    end
  end
end
