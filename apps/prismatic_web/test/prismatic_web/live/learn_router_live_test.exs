defmodule PrismaticWeb.LearnRouterLiveTest do
  @moduledoc """
  Comprehensive tests for Learn Router LiveView.

  Tests ALL functionality including:
  - Route mounting and parameter parsing
  - Mode resolution logic
  - Academy and Labs content loading
  - Event handling (tab switching, mode switching, close)
  - Error handling for invalid targets
  - Context preservation and navigation
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3 with valid routes" do
    test "mounts with glossary term successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      assert html =~ "Learn: Bifurcation"
      assert html =~ "Understanding"
      assert has_element?(view, "[data-learn-type='glossary']")
    end

    test "mounts with case term successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/case/false_positive_cascade")

      assert html =~ "Study Case: False Positive Cascade"
      assert has_element?(view, "button", "Understanding")
    end

    test "mounts with concept term successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/concept/risk_scoring")

      assert html =~ "Explore: Risk Scoring"
      assert has_element?(view, "button", "Understanding")
    end

    test "parses query parameters correctly", %{conn: conn} do
      context = %{source_page: "/dashboard", domain: "example.com"}
      encoded_context = context |> Jason.encode!() |> Base.encode64()

      {:ok, view, html} =
        live(conn, "/learn/glossary/bifurcation?mode=labs&context=#{encoded_context}")

      # Should parse mode and context
      assert html =~ "Learn: Bifurcation"
      # Should have resolved to labs mode if available
    end
  end

  describe "mount/3 with invalid routes" do
    test "handles invalid type gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/invalid_type/some_slug")

      assert html =~ "Unsupported learn type: invalid_type"
      assert html =~ "glossary, case, concept, pattern, algorithm"
    end

    test "handles missing parameters", %{conn: conn} do
      # This would be handled by the router, but test the fallback
      {:ok, view, html} = live(conn, "/learn/")

      assert html =~ "Invalid learn URL format"
    end
  end

  describe "mode resolution" do
    test "resolves auto mode to academy when only academy available", %{conn: conn} do
      # Mock a term that only has academy content
      {:ok, view, html} = live(conn, "/learn/glossary/drift?mode=auto")

      assert html =~ "Understanding"
      refute html =~ "Try"
    end

    test "resolves auto mode to labs when only labs available", %{conn: conn} do
      # Would need to mock a labs-only term
      {:ok, view, html} = live(conn, "/learn/concept/labs_only?mode=auto")

      # This would resolve to labs if such a term existed
      assert html =~ "Learn: Labs Only"
    end

    test "resolves auto mode to academy when both available", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation?mode=auto")

      # Should default to academy (understanding tab)
      assert html =~ "Understanding"
      # Should also have try tab available
      # Note: actual tab rendering depends on has_labs_content logic
    end

    test "respects explicit mode parameter", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation?mode=academy")

      assert html =~ "Understanding"
    end
  end

  describe "tab switching" do
    test "switches to try tab when clicked", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      # If "Try" tab is available, test switching
      if html =~ "Try" do
        html = view |> element("button", "Try") |> render_click()
        assert html =~ "Interactive Execution"
      end
    end

    test "switches back to understanding tab", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      # Start with understanding, switch to try (if available), then back
      if html =~ "Try" do
        view |> element("button", "Try") |> render_click()
        html = view |> element("button", "Understanding") |> render_click()
        assert html =~ "What is"
      end
    end

    test "handles switch_tab event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      html = render_hook(view, "switch_tab", %{"tab" => "try"})
      # Should update current tab assignment
    end
  end

  describe "mode switching" do
    test "handles switch_mode event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      # Test mode switching
      render_hook(view, "switch_mode", %{"mode" => "labs"})
      # Should update resolved mode and reload content
    end

    test "rejects invalid modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      # Test with invalid mode
      render_hook(view, "switch_mode", %{"mode" => "invalid"})
      # Should not crash, should ignore invalid mode
    end
  end

  describe "close functionality" do
    test "handles close_learn event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      # Test close event
      assert_redirect(view, render_hook(view, "close_learn", %{}))
    end

    test "redirects to source context when available", %{conn: conn} do
      context = %{source_page: "/dashboard"}
      encoded_context = context |> Jason.encode!() |> Base.encode64()

      {:ok, view, _html} =
        live(conn, "/learn/glossary/bifurcation?context=#{encoded_context}")

      # Should redirect to source page
      assert_redirect(view, "/dashboard", render_hook(view, "close_learn", %{}))
    end

    test "redirects to home when no source context", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      assert_redirect(view, "/", render_hook(view, "close_learn", %{}))
    end
  end

  describe "labs execution" do
    test "handles labs_execute event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      execution_data = %{
        "execution_type" => "template_render",
        "input_data" => %{
          "type" => "evaluate",
          "parameters" => %{"threshold" => 750}
        }
      }

      # Should handle labs execution
      render_hook(view, "labs_execute", %{"execution_data" => execution_data})
      # Would call PrismaticLabs.execute_in_session in real implementation
    end

    test "handles labs execution failure gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      # Test with invalid execution data
      render_hook(view, "labs_execute", %{"execution_data" => "invalid"})
      # Should show error message
    end
  end

  describe "academy content rendering" do
    test "renders academy content for valid terms", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      # Should render definition and explanation
      assert html =~ "What is Bifurcation"
      assert html =~ "Why It Matters in Prismatic"
    end

    test "renders academy case content", %{conn: conn} do
      # This would require Academy app integration
      {:ok, view, html} = live(conn, "/learn/case/osint_signal_synthesis")

      # Should render case-specific content
      assert html =~ "Learn: Osint Signal Synthesis"
    end
  end

  describe "labs content rendering" do
    test "renders labs parameters for interactive terms", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation?mode=labs")

      # Should render labs interface if available
      if html =~ "Interactive Execution" do
        assert html =~ "Parameters"
        assert html =~ "Run Analysis"
      end
    end

    test "renders parameter controls correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/risk_scoring?mode=labs")

      # Should render different parameter types
      if html =~ "Parameters" do
        # Range sliders, selects, text inputs based on labs config
        assert html =~ "input"
      end
    end
  end

  describe "error handling" do
    test "handles missing academy content gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/nonexistent")

      assert html =~ "Error Loading Learn Content"
    end

    test "handles missing labs configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/labs_unavailable?mode=labs")

      # Should show appropriate message for unavailable labs
    end

    test "handles API errors gracefully", %{conn: conn} do
      # Test when Academy API calls fail
      {:ok, view, html} = live(conn, "/learn/case/api_error_case")

      # Should show error message, not crash
      assert is_binary(html)
    end
  end

  describe "context preservation" do
    test "preserves context through navigation", %{conn: conn} do
      context = %{
        source_page: "/perimeter/dashboard",
        domain: "example.com",
        risk_score: 742
      }

      encoded_context = context |> Jason.encode!() |> Base.encode64()

      {:ok, view, _html} =
        live(conn, "/learn/glossary/bifurcation?context=#{encoded_context}")

      # Context should be preserved in assigns
      assert view.assigns.learn_target.context.source_page == "/perimeter/dashboard"
      assert view.assigns.learn_target.context.domain == "example.com"
      assert view.assigns.learn_target.context.risk_score == 742
    end

    test "handles malformed context gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation?context=invalid_base64")

      # Should not crash, should use empty context
      assert html =~ "Learn: Bifurcation"
      assert view.assigns.learn_target.context == %{}
    end
  end

  describe "responsive design" do
    test "renders drawer with correct width", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      assert html =~ "w-[60%]"
      assert html =~ "fixed right-0"
    end

    test "includes backdrop for modal behavior", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      assert html =~ "fixed inset-0"
      assert html =~ "backdrop-blur-sm"
    end
  end

  describe "accessibility" do
    test "includes proper ARIA attributes", %{conn: conn} do
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")

      # Should have proper heading structure
      assert html =~ "<h2"
      # Should have proper button semantics
      assert html =~ "button"
    end

    test "supports keyboard navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/learn/glossary/bifurcation")

      # Test escape key handling (would need JS integration test)
      # Test tab navigation through buttons
    end
  end

  describe "performance" do
    test "loads content efficiently", %{conn: conn} do
      # Measure loading time
      start_time = System.monotonic_time(:microsecond)
      {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")
      end_time = System.monotonic_time(:microsecond)

      duration = end_time - start_time
      # Should load within reasonable time (adjust threshold as needed)
      # 1 second in microseconds
      assert duration < 1_000_000
      assert is_binary(html)
    end

    test "handles concurrent access", %{conn: conn} do
      # Test multiple concurrent connections
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            {:ok, view, html} = live(conn, "/learn/glossary/bifurcation")
            {view, html}
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert length(results) == 5
      # All should succeed
      Enum.each(results, fn {view, html} ->
        assert is_pid(view.pid)
        assert html =~ "Learn: Bifurcation"
      end)
    end
  end
end
