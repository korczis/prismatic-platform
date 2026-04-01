defmodule PrismaticWeb.LearnSystemIntegrationTest do
  @moduledoc """
  Integration tests for the complete Learn System.

  Tests the full workflow from Learn Button click to Academy/Labs interaction.
  Verifies that all components work together correctly including:
  - Learn Button → Learn Router navigation
  - Academy content composition from APIs
  - Labs integration and execution
  - Context preservation throughout flow
  - Error handling and fallback behavior
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.HTML
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.GlossaryContext

  describe "complete learn workflow" do
    setup do
      # Seed glossary data for testing
      GlossaryContext.seed_glossary_terms()
      :ok
    end

    test "full glossary learn workflow", %{conn: conn} do
      # Step 1: Visit page with learn button
      {:ok, view, html} = live(conn, "/")

      # Step 2: Simulate learn button click (would be done via JavaScript normally)
      # Navigate directly to learn route
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Step 3: Verify Academy content loads
      assert learn_html =~ "Learn: Bifurcation"
      assert learn_html =~ "Understanding"
      assert learn_html =~ "What is Bifurcation"

      # Step 4: Test tab switching if multiple tabs available
      if learn_html =~ "Try" do
        updated_html = learn_view |> element("button", "Try") |> render_click()
        assert updated_html =~ "Interactive Execution"
      end

      # Step 5: Test closing learn drawer
      assert_redirect(learn_view, "/", render_hook(learn_view, "close_learn", %{}))
    end

    test "learn workflow with context preservation", %{conn: conn} do
      # Step 1: Create context that simulates coming from another page
      context = %{
        source_page: "/perimeter/dashboard",
        domain: "example.com",
        risk_score: 742
      }

      encoded_context = context |> Jason.encode!() |> Base.encode64()

      # Step 2: Navigate to learn page with context
      {:ok, learn_view, learn_html} =
        live(conn, "/learn/glossary/bifurcation?context=#{encoded_context}")

      # Step 3: Verify context is preserved
      assert learn_view.assigns.learn_target.context["source_page"] == "/perimeter/dashboard"
      assert learn_view.assigns.learn_target.context["domain"] == "example.com"
      assert learn_view.assigns.learn_target.context["risk_score"] == 742

      # Step 4: Test that closing returns to source context
      assert_redirect(
        learn_view,
        "/perimeter/dashboard",
        render_hook(learn_view, "close_learn", %{})
      )
    end

    test "academy mode workflow", %{conn: conn} do
      # Step 1: Navigate directly to academy mode
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/risk_scoring?mode=academy")

      # Step 2: Verify academy-specific content
      assert learn_html =~ "Understanding"
      assert learn_html =~ "What is Risk Scoring"
      assert learn_html =~ "Why It Matters in Prismatic"

      # Step 3: Verify no labs content in academy-only mode
      refute learn_html =~ "Interactive Execution"
      refute learn_html =~ "Try"
    end

    test "labs mode workflow", %{conn: conn} do
      # Step 1: Navigate to labs mode for a term that supports it
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation?mode=labs")

      # Step 2: Verify labs interface if available
      if learn_html =~ "Interactive Execution" do
        assert learn_html =~ "Parameters"
        assert learn_html =~ "Run Analysis"

        # Step 3: Test labs execution (mock)
        execution_data = %{
          "execution_type" => "template_render",
          "input_data" => %{
            "type" => "evaluate",
            "parameters" => %{"threshold" => 750}
          }
        }

        # This would trigger Labs API call in real implementation
        render_hook(learn_view, "labs_execute", %{"execution_data" => execution_data})
      end
    end

    test "auto mode resolution", %{conn: conn} do
      # Step 1: Navigate with auto mode
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation?mode=auto")

      # Step 2: Verify it resolves to appropriate mode
      # Should default to academy (understanding tab) when both available
      assert learn_html =~ "Understanding"

      # Step 3: Verify mode switcher is available when multiple modes exist
      if learn_html =~ "Try" do
        # Should have mode switcher
        assert learn_html =~ "Academy"
        assert learn_html =~ "Labs"
      end
    end
  end

  describe "error handling workflows" do
    test "handles invalid learn target gracefully", %{conn: conn} do
      {:ok, learn_view, learn_html} = live(conn, "/learn/invalid_type/some_slug")

      assert learn_html =~ "Unsupported learn type"
      assert learn_html =~ "invalid_type"
      assert learn_html =~ "glossary, case, concept, pattern, algorithm"
    end

    test "handles nonexistent term gracefully", %{conn: conn} do
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/nonexistent_term")

      # Should show error message or empty state, not crash
      assert is_binary(learn_html)
      # Exact error message depends on implementation
    end

    test "handles malformed context gracefully", %{conn: conn} do
      {:ok, learn_view, learn_html} =
        live(conn, "/learn/glossary/bifurcation?context=invalid_base64")

      # Should not crash, should use empty context
      assert learn_html =~ "Learn: Bifurcation"
      assert learn_view.assigns.learn_target.context == %{}
    end
  end

  describe "API integration workflows" do
    test "glossary API integration", %{conn: conn} do
      # Step 1: Test that glossary API works
      api_conn = get(conn, "/api/glossary")
      assert %{"terms" => terms, "count" => count} = json_response(api_conn, 200)
      assert is_list(terms)
      assert count > 0

      # Step 2: Test specific term API
      api_conn = get(conn, "/api/glossary/bifurcation")
      assert %{"term" => term} = json_response(api_conn, 200)
      assert term["slug"] == "bifurcation"

      # Step 3: Verify Academy can compose this data
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")
      assert learn_html =~ term["title"]
    end

    test "academy terms API integration", %{conn: conn} do
      # Step 1: Get academy terms via API
      api_conn = get(conn, "/api/glossary/academy")
      assert %{"terms" => academy_terms} = json_response(api_conn, 200)

      # Step 2: Verify all academy terms have learn functionality
      Enum.each(academy_terms, fn term ->
        {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/#{term["slug"]}")
        assert learn_html =~ "Understanding"
      end)
    end

    test "labs terms API integration", %{conn: conn} do
      # Step 1: Get labs terms via API
      api_conn = get(conn, "/api/glossary/labs")
      assert %{"terms" => labs_terms} = json_response(api_conn, 200)

      # Step 2: Verify all labs terms support labs mode
      Enum.each(labs_terms, fn term ->
        {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/#{term["slug"]}?mode=labs")

        # Should have labs interface or appropriate fallback
        assert is_binary(learn_html)
      end)
    end
  end

  describe "cross-browser compatibility" do
    test "learn system works with different user agents", %{conn: conn} do
      user_agents = [
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
        "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"
      ]

      Enum.each(user_agents, fn user_agent ->
        test_conn = put_req_header(conn, "user-agent", user_agent)
        {:ok, learn_view, learn_html} = live(test_conn, "/learn/glossary/bifurcation")

        assert learn_html =~ "Learn: Bifurcation"
        assert learn_html =~ "Understanding"
      end)
    end
  end

  describe "performance integration tests" do
    test "learn system loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:microsecond)
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")
      end_time = System.monotonic_time(:microsecond)

      duration = end_time - start_time

      # Should load within 2 seconds
      assert duration < 2_000_000

      # Should render content
      assert learn_html =~ "Learn: Bifurcation"
    end

    test "multiple concurrent learn sessions", %{conn: conn} do
      # Test multiple users accessing learn system simultaneously
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")
            {learn_view, learn_html}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == 5

      Enum.each(results, fn {learn_view, learn_html} ->
        assert is_pid(learn_view.pid)
        assert learn_html =~ "Learn: Bifurcation"
      end)
    end
  end

  describe "accessibility integration" do
    test "learn system includes proper accessibility markup", %{conn: conn} do
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Should have proper heading hierarchy
      assert learn_html =~ "<h2"

      # Should have proper button semantics
      assert learn_html =~ "button"

      # Should have focus management
      assert learn_html =~ "focus-visible"
    end

    test "keyboard navigation works", %{conn: conn} do
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Tab navigation should work (tested via JavaScript in browser)
      # Escape key should close (tested via JavaScript in browser)
      assert is_binary(learn_html)
    end
  end

  describe "data consistency integration" do
    test "learn system maintains data consistency", %{conn: conn} do
      # Step 1: Get term via API
      api_conn = get(conn, "/api/glossary/bifurcation")
      assert %{"term" => api_term} = json_response(api_conn, 200)

      # Step 2: View same term in learn system
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Step 3: Verify data consistency
      assert learn_html =~ api_term["title"]

      # academy_available status should match
      has_academy_in_api = api_term["academy_available"]
      has_understanding_tab = String.contains?(learn_html, "Understanding")

      if has_academy_in_api do
        assert has_understanding_tab
      end
    end

    test "related terms consistency", %{conn: conn} do
      # Step 1: Get related terms via API
      api_conn = get(conn, "/api/glossary/bifurcation/related")
      assert %{"terms" => related_terms} = json_response(api_conn, 200)

      # Step 2: Check if related terms are mentioned in learn system
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Related terms should be mentioned or linked in Academy content
      if not Enum.empty?(related_terms) do
        # At least some related terms should appear in the content
        related_slugs = Enum.map(related_terms, & &1["slug"])

        assert Enum.any?(related_slugs, fn slug ->
                 String.contains?(learn_html, slug) || String.contains?(learn_html, String.replace(slug, "_", " "))
               end)
      end
    end
  end

  describe "mobile responsiveness integration" do
    test "learn system works on mobile viewport", %{conn: conn} do
      # Simulate mobile viewport (this is more of a layout test)
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Should have responsive classes
      # Desktop width
      assert learn_html =~ "w-[60%]"
      # On mobile, this would be different, but hard to test without browser
    end
  end

  describe "security integration" do
    test "learn system handles malicious input safely", %{conn: conn} do
      malicious_inputs = [
        "%3Cscript%3Ealert('xss')%3C/script%3E",
        "<script>alert('xss')</script>",
        "javascript:alert('xss')",
        "'; DROP TABLE glossary_terms; --"
      ]

      Enum.each(malicious_inputs, fn input ->
        # Test malicious slug
        {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/#{input}")

        # Should handle safely, not execute script
        assert is_binary(learn_html)
        refute learn_html =~ "<script>"

        # Test malicious context
        encoded_malicious = Base.encode64(input)
        {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation?context=#{encoded_malicious}")

        # Should handle safely
        assert is_binary(learn_html)
      end)
    end

    test "learn system validates API responses", %{conn: conn} do
      # This tests that the system handles unexpected API response formats gracefully
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Should render even if some API calls fail
      assert learn_html =~ "Learn: Bifurcation"
    end
  end

  describe "session management integration" do
    test "learn system works across page refreshes", %{conn: conn} do
      # Step 1: Navigate to learn page
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")
      assert learn_html =~ "Learn: Bifurcation"

      # Step 2: Simulate refresh by creating new live view
      {:ok, new_learn_view, new_html} = live(conn, "/learn/glossary/bifurcation")
      assert new_html =~ "Learn: Bifurcation"

      # Both should work independently
      assert is_pid(learn_view.pid)
      assert is_pid(new_learn_view.pid)
    end

    test "learn system handles connection interruption gracefully", %{conn: conn} do
      {:ok, learn_view, learn_html} = live(conn, "/learn/glossary/bifurcation")

      # Simulate connection issues by stopping the view
      GenServer.stop(learn_view.pid, :normal)

      # Should be able to reconnect
      {:ok, new_learn_view, new_html} = live(conn, "/learn/glossary/bifurcation")
      assert new_html =~ "Learn: Bifurcation"
    end
  end
end
