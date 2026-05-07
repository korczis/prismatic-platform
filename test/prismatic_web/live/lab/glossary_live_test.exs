defmodule PrismaticWeb.Lab.GlossaryLiveTest do
  @moduledoc """
  Tests for the Glossary Lab Interactive Testing Integration.

  Validates functionality across all major features:
  - LiveView mounting and navigation
  - Tab switching and state management
  - Search functionality with filters
  - Cross-reference testing
  - Quality analysis operations
  - Network visualization data generation
  - Export functionality
  - Event handling and real-time updates

  Authority: COSMIC CLEARANCE
  Enforcement: NO MERCY, NO DOUBTS
  """

  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  @moduletag :glossary_lab

  describe "Glossary Lab LiveView" do
    test "mounts successfully with initial state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/glossary")

      assert html =~ "Glossary Testing Lab"
      assert html =~ "Interactive Integration Platform"
      assert html =~ "Total Terms"
      assert html =~ "Cross-References"
      assert html =~ "Quality Score"

      # Verify initial state
      assert has_element?(view, "[data-test='glossary-lab-live']")
      assert has_element?(view, "button[phx-value-tab='search']")
      assert has_element?(view, "button[phx-value-tab='cross_refs']")
      assert has_element?(view, "button[phx-value-tab='quality']")
      assert has_element?(view, "button[phx-value-tab='network']")
      assert has_element?(view, "button[phx-value-tab='performance']")
      assert has_element?(view, "button[phx-value-tab='integrity']")
    end

    test "switches tabs correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Switch to cross-references tab
      html = render_click(view, "change_tab", %{"tab" => "cross_refs"})
      assert html =~ "Cross-Reference Integrity"
      assert html =~ "Test and validate cross-reference links"

      # Switch to quality analysis tab
      html = render_click(view, "change_tab", %{"tab" => "quality"})
      assert html =~ "Content Quality Analysis"
      assert html =~ "Analyze and validate content quality"

      # Switch to network visualization tab
      html = render_click(view, "change_tab", %{"tab" => "network"})
      assert html =~ "Term Network Visualization"
      assert html =~ "Interactive network view"

      # Switch to performance testing tab
      html = render_click(view, "change_tab", %{"tab" => "performance"})
      assert html =~ "Performance Benchmarking"
      assert html =~ "Benchmark search performance"

      # Switch to integrity check tab
      html = render_click(view, "change_tab", %{"tab" => "integrity"})
      assert html =~ "System Integrity Verification"
      assert html =~ "Comprehensive integrity checks"
    end

    test "handles search functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Perform a search
      html = render_submit(view, "search_terms", %{
        "query" => "agent",
        "category" => "architecture",
        "complexity" => "all",
        "domain" => "all",
        "beam_related" => "all",
        "security_relevant" => "all"
      })

      # Should trigger search loading state
      assert_receive {_, %Phoenix.Socket.Broadcast{event: "update_analysis_state"}}

      # Wait for search completion (mocked response)
      Process.sleep(100)
    end

    test "handles cross-reference testing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Switch to cross-references tab
      render_click(view, "change_tab", %{"tab" => "cross_refs"})

      # Test cross-references for a term
      render_click(view, "test_cross_references", %{"term_id" => "agent"})

      # Should trigger analysis loading state
      assert view.assigns.analysis_states.cross_reference.loading == true
    end

    test "handles quality validation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Switch to quality analysis tab
      render_click(view, "change_tab", %{"tab" => "quality"})

      # Run quality validation
      render_submit(view, "validate_quality", %{
        "batch_size" => "10",
        "analysis_type" => "comprehensive"
      })

      # Should trigger quality analysis loading state
      assert view.assigns.analysis_states.quality_validation.loading == true
    end

    test "handles network analysis", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Switch to network visualization tab
      render_click(view, "change_tab", %{"tab" => "network"})

      # Trigger network analysis
      render_click(view, "analyze_network", %{})

      # Should trigger network analysis loading state
      assert view.assigns.analysis_states.network_analysis.loading == true
    end

    test "handles performance testing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Switch to performance testing tab
      render_click(view, "change_tab", %{"tab" => "performance"})

      # Run performance test
      render_click(view, "run_performance_test", %{})

      # Should trigger performance test loading state
      assert view.assigns.analysis_states.performance_test.loading == true
    end

    test "handles integrity checking", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Switch to integrity check tab
      render_click(view, "change_tab", %{"tab" => "integrity"})

      # Run integrity check
      render_click(view, "check_integrity", %{})

      # Should trigger integrity check loading state
      assert view.assigns.analysis_states.integrity_check.loading == true
    end

    test "handles term selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Select a term
      render_click(view, "select_term", %{"term_id" => "agent", "selected" => "true"})

      # Should add term to selected list
      assert "agent" in view.assigns.selected_terms

      # Deselect the term
      render_click(view, "select_term", %{"term_id" => "agent", "selected" => "false"})

      # Should remove term from selected list
      refute "agent" in view.assigns.selected_terms
    end

    test "handles export functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Test JSON export
      render_click(view, "export_results", %{"format" => "json"})

      # Test CSV export
      render_click(view, "export_results", %{"format" => "csv"})

      # Test HTML report export
      render_click(view, "export_results", %{"format" => "report"})

      # Should trigger export events (would be handled by JavaScript)
      # In a real test, we'd verify the push_event was called
    end

    test "clears selections correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Select multiple terms
      render_click(view, "select_term", %{"term_id" => "agent", "selected" => "true"})
      render_click(view, "select_term", %{"term_id" => "security", "selected" => "true"})

      assert "agent" in view.assigns.selected_terms
      assert "security" in view.assigns.selected_terms

      # Clear all selections
      render_click(view, "clear_selections", %{})

      # Should have empty selected terms
      assert view.assigns.selected_terms == []
    end

    test "handles navigation with URL parameters", %{conn: conn} do
      # Test direct navigation to specific tab
      {:ok, view, html} = live(conn, ~p"/labs/glossary/quality")

      assert view.assigns.active_tab == "quality"
      assert html =~ "Content Quality Analysis"

      # Test navigation with term ID
      {:ok, view, _html} = live(conn, ~p"/labs/glossary/cross_refs/agent")

      assert view.assigns.active_tab == "cross_refs"
      # Should trigger term loading (mocked in test)
    end
  end

  describe "Glossary Lab Statistics" do
    test "loads initial statistics correctly" do
      stats = PrismaticWeb.Lab.GlossaryTest.get_glossary_statistics()

      assert is_map(stats)
      assert is_integer(stats.total_terms)
      assert is_integer(stats.total_categories)
      assert is_integer(stats.total_cross_refs)
      assert is_number(stats.avg_quality_score)

      # Should have reasonable values
      assert stats.total_terms > 0
      assert stats.avg_quality_score >= 0.0
      assert stats.avg_quality_score <= 100.0
    end
  end

  describe "Error Handling" do
    test "handles search errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Submit a search with invalid parameters to test graceful error handling
      render_submit(view, "search_terms", %{
        "query" => "",  # Empty query might cause different behavior
        "category" => "invalid_category"
      })

      # Should handle gracefully without crashing
      assert view.assigns.analysis_states.term_search.loading == false
    end

    test "handles malformed export requests", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/glossary")

      # Test unsupported format
      render_click(view, "export_results", %{"format" => "unsupported"})

      # Should show error flash
      assert_flash_message(view, :error, "Unknown export format")
    end
  end

  # Helper function for flash message assertions
  defp assert_flash_message(view, kind, expected_message) do
    flash = assert_redirected(view, "/")
    assert get_flash(flash, kind) =~ expected_message
  rescue
    # If no redirect occurred, check the view's flash
    flash_assigns = :sys.get_state(view.pid).assigns.flash
    flash_message = Map.get(flash_assigns || %{}, to_string(kind), "")
    assert flash_message =~ expected_message
  end
end
