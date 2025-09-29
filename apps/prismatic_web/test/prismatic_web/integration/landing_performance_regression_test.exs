defmodule PrismaticWeb.Integration.LandingPerformanceRegressionTest do
  @moduledoc """
  Performance regression test for the Prismatic Platform landing page.
  
  Ensures the landing page meets performance requirements:
  - Load time < 1.5 seconds
  - Reasonable HTML size
  - No performance anti-patterns
  - Optimal resource usage
  """
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  describe "Landing Page Performance" do
    test "landing page loads within performance budget", %{conn: conn} do
      # Measure load time
      start_time = System.monotonic_time()
      {:ok, view, html} = live(conn, "/")
      end_time = System.monotonic_time()
      
      load_time_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)
      
      # Performance requirements
      assert load_time_ms < 1500, "Landing page took #{load_time_ms}ms to load (should be < 1500ms)"
      
      # HTML size should be reasonable
      html_size = byte_size(html)
      assert html_size > 20000, "Landing page too small (#{html_size} bytes) - missing content?"
      assert html_size < 300000, "Landing page too large (#{html_size} bytes) - performance issue?"
      
      # Should not have excessive nesting
      div_count = html |> String.split("<div") |> length()
      assert div_count < 200, "Too many div elements (#{div_count}) - consider optimization"
    end

    test "no performance anti-patterns", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Should not have external dependencies that could slow loading
      refute html =~ "cdn.", "External CDN dependencies found - use local assets"
      refute html =~ "googleapis.com", "Google APIs found - could impact performance"
      refute html =~ "fontawesome.com", "External font dependencies found"
      
      # Should use efficient CSS classes
      assert html =~ "bg-gradient-to-", "Gradient classes should be present"
      assert html =~ "hover:", "Hover states should be present"
      assert html =~ "transition-", "Transitions should be present for smooth UX"
    end

    test "efficient asset usage", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # SVG icons should be inline (more efficient than image files)
      svg_count = html |> String.split("<svg") |> length() - 1
      assert svg_count > 10, "Should have multiple inline SVG icons for performance"
      
      # Should not have large image files embedded
      refute html =~ "data:image/png;base64,", "Large embedded images found - use optimized assets"
      refute html =~ "data:image/jpeg;base64,", "Large embedded images found - use optimized assets"
    end

    test "memory efficiency during rendering", %{conn: conn} do
      # Monitor memory usage during rendering
      memory_before = :erlang.memory(:total)
      
      {:ok, _view, _html} = live(conn, "/")
      
      memory_after = :erlang.memory(:total)
      memory_used = memory_after - memory_before
      
      # Should not use excessive memory for rendering
      memory_mb = memory_used / (1024 * 1024)
      assert memory_mb < 50, "Landing page used #{memory_mb}MB memory - optimize rendering"
    end

    test "CSS class efficiency", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      
      # Count unique CSS classes to ensure we're not bloating
      classes = html
        |> String.split("class=\"")
        |> Enum.drop(1)
        |> Enum.map(fn line -> 
          line
          |> String.split("\"")
          |> List.first()
          |> String.split(" ")
        end)
        |> List.flatten()
        |> Enum.filter(fn class -> String.length(class) > 0 end)
        |> Enum.uniq()
        |> length()
      
      # Should use reasonable number of unique classes
      assert classes < 200, "Too many unique CSS classes (#{classes}) - consider consolidation"
      assert classes > 50, "Too few CSS classes (#{classes}) - might be missing styling"
    end
  end

  describe "Scalability Testing" do
    test "multiple concurrent users", %{conn: conn} do
      # Simulate multiple concurrent users
      tasks = Enum.map(1..5, fn _i ->
        Task.async(fn ->
          start_time = System.monotonic_time()
          {:ok, _view, _html} = live(conn, "/")
          end_time = System.monotonic_time()
          System.convert_time_unit(end_time - start_time, :native, :millisecond)
        end)
      end)
      
      load_times = Enum.map(tasks, &Task.await/1)
      avg_load_time = Enum.sum(load_times) / length(load_times)
      max_load_time = Enum.max(load_times)
      
      # Performance should be consistent under load
      assert avg_load_time < 2000, "Average load time #{avg_load_time}ms too high under load"
      assert max_load_time < 3000, "Max load time #{max_load_time}ms too high under load"
    end

    test "resource cleanup after page visits", %{conn: conn} do
      # Test that resources are properly cleaned up
      memory_start = :erlang.memory(:total)
      
      # Simulate multiple page visits
      Enum.each(1..10, fn _i ->
        {:ok, view, _html} = live(conn, "/")
        # Simulate user leaving page
        GenServer.stop(view.pid)
      end)
      
      # Force garbage collection
      :erlang.garbage_collect()
      
      memory_end = :erlang.memory(:total)
      memory_growth = memory_end - memory_start
      memory_growth_mb = memory_growth / (1024 * 1024)
      
      # Should not have significant memory leaks
      assert memory_growth_mb < 10, "Potential memory leak: #{memory_growth_mb}MB growth"
    end
  end
end
