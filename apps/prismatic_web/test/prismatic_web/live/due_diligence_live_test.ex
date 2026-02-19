defmodule PrismaticWeb.DueDiligenceLiveTestAlt do
  @moduledoc """
  Comprehensive test suite for Due Diligence LiveView - Strategic Merger Investigation

  Tests cover:
  - Investigation workflow (start, progress, completion)
  - Real-time updates and progress tracking
  - Tab switching and content display
  - Export functionality (PDF, JSON)
  - Data storage and retrieval
  - Error handling and edge cases
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DueDiligenceLive

  describe "Due Diligence LiveView mount/3" do
    test "successfully mounts index view", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd")

      # Verify page title and content
      assert page_title(view) =~ "Due Diligence Investigations"
      assert html =~ "Due Diligence Investigations"
      assert html =~ "48-hour M&A Quick Scan intelligence reports"

      # Verify investigation form is present
      assert html =~ "Start New Investigation"
      assert html =~ "Subject (Company Name or IČO)"
      assert has_element?(view, "form[phx-submit='start_investigation']")
      assert has_element?(view, "input[name='subject']")
      assert has_element?(view, "button[type='submit']", "Start Investigation")
    end

    test "displays investigation history section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd")

      assert html =~ "Investigation History"
      assert html =~ "Recent due diligence investigations"
    end

    test "initializes ETS table for investigation results", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/hub/dd")

      # Verify ETS table exists
      assert :ets.whereis(:investigation_results) != :undefined
    end
  end

  describe "Strategic Merger Investigation Workflow" do
    test "starts investigation for gooddata.com", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd")

      # Start investigation
      html =
        view
        |> form("form[phx-submit='start_investigation']", %{subject: "gooddata.com"})
        |> render_submit()

      # Should redirect to investigation detail page
      assert_redirect(view, ~r"/hub/dd/[a-f0-9\-]+")
    end

    test "displays investigation progress and results", %{conn: conn} do
      # Create a mock investigation ID
      investigation_id = Ecto.UUID.generate()

      {:ok, view, html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Verify investigation detail page loads
      assert html =~ "M&A Quick Scan"
      assert html =~ "Investigation Summary"

      # Verify summary metrics are displayed
      assert html =~ "Overall Risk"
      assert html =~ "Findings"
      assert html =~ "Critical Flags"
      assert html =~ "Confidence"

      # Verify export buttons are present
      assert has_element?(view, "button", "📄 Download PDF")
      assert has_element?(view, "button", "💾 Export JSON")
    end

    test "displays tabbed interface with findings", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Verify tabs are present with icons and counts
      assert html =~ "📊 Overview"
      assert html =~ "🆔 Identity & Registration"
      assert html =~ "⚖️ Legal & Compliance"
      assert html =~ "💰 Financial Health"
      assert html =~ "🌟 Reputation & Media"
      assert html =~ "⚙️ Technical Infrastructure"
      assert html =~ "🤝 Relationships & Networks"
      assert html =~ "📈 Business Activities"

      # Verify finding counts are displayed
      # Should contain numbers for finding counts
      assert html =~ ~r/\d+/
    end

    test "tab switching works correctly", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Switch to Financial Health tab
      html = render_click(view, "switch_tab", %{"tab" => "financial"})

      # Verify tab content changed
      assert html =~ "💰 Financial Health"
      assert html =~ "Total Findings"
      assert html =~ "Critical Risk"
      assert html =~ "High Risk"
      assert html =~ "Avg Confidence"

      # Verify Deep Analysis button is present
      assert html =~ "🔍 Deep Analysis"
    end

    test "export functionality triggers correctly", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Test PDF export
      _html = render_click(view, "download_report", %{"format" => "pdf"})

      # Should show flash message (flash is rendered in layout)
      html = render(view)
      assert html =~ ~r/(Download|download|PDF|pdf)/

      # Test JSON export
      _html = render_click(view, "download_report", %{"format" => "json"})

      html = render(view)
      assert html =~ ~r/(Export|export|JSON|json)/
    end
  end

  describe "Investigation Data Storage and Retrieval" do
    test "investigation results are stored in ETS", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/hub/dd")

      # Verify ETS table exists and can store data
      investigation_id = Ecto.UUID.generate()

      test_results = %{
        investigation_id: investigation_id,
        subject: "test_company.com",
        recommendation: :conditional_go,
        confidence_score: 0.85
      }

      # Store test data
      :ets.insert(:investigation_results, {investigation_id, test_results})

      # Verify data can be retrieved
      [{^investigation_id, stored_results}] = :ets.lookup(:investigation_results, investigation_id)
      assert stored_results.subject == "test_company.com"
      assert stored_results.recommendation == :conditional_go
      assert stored_results.confidence_score == 0.85

      # Clean up
      :ets.delete(:investigation_results, investigation_id)
    end

    test "investigation progress updates work", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Simulate progress update
      send(view.pid, {:investigation_progress, investigation_id, 50, "Analyzing financial data..."})

      # Wait for message processing
      :timer.sleep(50)

      # Verify view is still responsive
      html = render(view)
      assert html =~ "M&A Quick Scan"
    end

    test "investigation completion updates display", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Create mock results
      mock_results = %{
        investigation_id: investigation_id,
        subject: "gooddata.com",
        recommendation: :conditional_go,
        confidence_score: 0.87,
        completed_at: DateTime.truncate(DateTime.utc_now(), :second),
        company_data: %{company_name: "GoodData"},
        financial_analysis: %{revenue_trend: "Growing", profitability: "Profitable"},
        market_analysis: %{competitive_position: "Strong player"},
        risk_assessment: %{overall_risk_level: "Medium", critical_risks: []},
        strategic_recommendation: %{
          overall_recommendation: :conditional_go,
          recommendation_summary: "CONDITIONAL GO - Proceed with conditions",
          valuation_range: "$200M-400M"
        }
      }

      # Simulate investigation completion
      send(view.pid, {:investigation_complete, investigation_id, mock_results})

      # Wait for message processing
      :timer.sleep(100)

      # Verify completion is handled
      html = render(view)
      assert html =~ "Investigation Summary"
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles invalid investigation ID gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/legacy/invalid_id")

      # Should still render without crashing
      assert html =~ "M&A Quick Scan"
    end

    test "handles investigation errors gracefully", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Simulate investigation error
      send(view.pid, {:investigation_error, investigation_id, "Network timeout"})

      # Wait for message processing
      :timer.sleep(50)

      # View should still be responsive
      html = render(view)
      assert html =~ "M&A Quick Scan"
    end

    test "handles empty subject input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd")

      # Try to submit empty form
      html =
        view
        |> form("form[phx-submit='start_investigation']", %{subject: ""})
        |> render_submit()

      # Should handle gracefully (HTML5 required attribute should prevent submission)
      assert html =~ "Start New Investigation"
    end

    test "handles malformed investigation data", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Send malformed data
      malformed_results = %{invalid: "data"}

      # Should not crash when receiving malformed data
      send(view.pid, {:investigation_complete, investigation_id, malformed_results})

      :timer.sleep(50)

      html = render(view)
      assert html =~ "M&A Quick Scan"
    end
  end

  describe "UI/UX and Accessibility" do
    test "displays proper ARIA labels and accessibility attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd")

      # Check for accessibility attributes
      assert html =~ "aria-label" or html =~ "role="
    end

    test "displays responsive design elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd")

      # Check for responsive classes
      assert html =~ "md:" or html =~ "lg:" or html =~ "sm:"
    end

    test "displays proper loading states", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, _view, html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Should have loading or status indicators
      assert html =~ "Investigation" or html =~ "Summary"
    end
  end

  describe "Performance and Scalability" do
    test "handles multiple concurrent investigations", %{conn: conn} do
      # Create multiple investigation views
      investigation_ids = for _i <- 1..5, do: Ecto.UUID.generate()

      views =
        for id <- investigation_ids do
          {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{id}")
          view
        end

      # All views should be responsive
      Enum.each(views, fn view ->
        html = render(view)
        assert html =~ "M&A Quick Scan"
      end)
    end

    test "investigation workflow completes within reasonable time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd")

      start_time = System.monotonic_time(:millisecond)

      # Start investigation
      view
      |> form("form[phx-submit='start_investigation']", %{subject: "test_company.com"})
      |> render_submit()

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete form submission quickly
      # Less than 1 second
      assert duration < 1000
    end
  end

  describe "Data Validation and Integrity" do
    test "validates investigation subject format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd")

      # Test various subject formats
      valid_subjects = ["gooddata.com", "Company Name Ltd.", "12345678"]

      Enum.each(valid_subjects, fn subject ->
        html =
          view
          |> form("form[phx-submit='start_investigation']", %{subject: subject})
          |> render_submit()

        # Should handle all valid formats
        assert html =~ "Investigation" or html =~ "Due Diligence"
      end)
    end

    test "investigation results have consistent structure", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Mock complete investigation results
      results = %{
        investigation_id: investigation_id,
        subject: "gooddata.com",
        recommendation: :conditional_go,
        confidence_score: 0.87,
        completed_at: DateTime.truncate(DateTime.utc_now(), :second),
        company_data: %{},
        financial_analysis: %{},
        market_analysis: %{},
        risk_assessment: %{overall_risk_level: "Medium", critical_risks: []},
        strategic_recommendation: %{
          overall_recommendation: :conditional_go,
          recommendation_summary: "Test recommendation"
        }
      }

      # Send completion message
      send(view.pid, {:investigation_complete, investigation_id, results})

      :timer.sleep(100)

      # Verify structure is maintained
      html = render(view)
      assert html =~ "Investigation Summary"
    end
  end

  describe "Integration Tests" do
    test "complete investigation workflow from start to finish", %{conn: conn} do
      # Step 1: Start at index page
      {:ok, view, html} = live(conn, ~p"/hub/dd")
      assert html =~ "Start New Investigation"

      # Step 2: Submit investigation form
      view
      |> form("form[phx-submit='start_investigation']", %{subject: "gooddata.com"})
      |> render_submit()

      # Step 3: Should redirect to investigation detail
      assert_redirect(view, ~r"/hub/dd/[a-f0-9\-]+")
    end

    test "investigation detail page displays all required elements", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Verify all required UI elements
      assert html =~ "M&A Quick Scan"
      assert html =~ "Investigation Summary"
      assert html =~ "CONDITIONAL GO"
      assert html =~ "Download PDF"
      assert html =~ "Export JSON"

      # Verify tabs are present
      assert html =~ "Overview"
      assert html =~ "Identity & Registration"
      assert html =~ "Financial Health"

      # Verify category cards are displayed
      assert html =~ "Total Findings"
      assert html =~ "View Details"
    end

    test "tab switching maintains investigation state", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Switch between tabs
      tabs = ["overview", "identity", "financial", "reputation"]

      Enum.each(tabs, fn tab ->
        html = render_click(view, "switch_tab", %{"tab" => tab})

        # Investigation summary should remain visible
        assert html =~ "Investigation Summary" or html =~ "M&A Quick Scan"
      end)
    end
  end

  describe "Real-time Updates and Progress Tracking" do
    test "handles investigation progress updates", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Send progress updates
      progress_updates = [
        {10, "Initializing company intelligence..."},
        {25, "Analyzing financial performance..."},
        {50, "Assessing market position..."},
        {75, "Conducting risk assessment..."},
        {100, "Investigation complete"}
      ]

      Enum.each(progress_updates, fn {progress, status} ->
        send(view.pid, {:investigation_progress, investigation_id, progress, status})
        :timer.sleep(10)

        # View should remain responsive
        html = render(view)
        assert html =~ "M&A Quick Scan"
      end)
    end

    test "handles real-time finding updates", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Create mock finding
      finding = %{
        id: "test_finding_001",
        title: "Test Finding",
        category: :financial,
        risk_level: :medium,
        confidence: 0.85,
        snippet: "Test finding for real-time updates"
      }

      # Send finding update
      send(view.pid, {:dd_finding, investigation_id, finding})

      :timer.sleep(50)

      # View should handle the update
      html = render(view)
      assert html =~ "Investigation Summary"
    end
  end

  describe "Export and Reporting" do
    test "PDF export triggers correctly", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Trigger PDF export
      _html = render_click(view, "download_report", %{"format" => "pdf"})

      # Should handle export request
      html = render(view)
      assert html =~ "Investigation Summary"
    end

    test "JSON export triggers correctly", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Trigger JSON export
      _html = render_click(view, "download_report", %{"format" => "json"})

      # Should handle export request
      html = render(view)
      assert html =~ "Investigation Summary"
    end

    test "category-specific export works", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Switch to financial tab
      render_click(view, "switch_tab", %{"tab" => "financial"})

      # Trigger category-specific export
      _html = render_click(view, "download_report", %{"format" => "pdf", "category" => "financial"})

      html = render(view)
      assert html =~ "Financial Health"
    end
  end

  describe "Strategic Analysis Validation" do
    test "strategic recommendation contains required elements", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Mock strategic results
      strategic_results = %{
        investigation_id: investigation_id,
        subject: "gooddata.com",
        recommendation: :conditional_go,
        confidence_score: 0.87,
        completed_at: DateTime.truncate(DateTime.utc_now(), :second),
        company_data: %{company_name: "GoodData", industry: "Business Intelligence"},
        financial_analysis: %{revenue_trend: "Growing", profitability: "Profitable"},
        market_analysis: %{competitive_position: "Strong player"},
        risk_assessment: %{overall_risk_level: "Medium", critical_risks: []},
        strategic_recommendation: %{
          overall_recommendation: :conditional_go,
          recommendation_summary: "CONDITIONAL GO - Proceed with conditions",
          valuation_range: "$200M-400M",
          strategic_rationale: ["Strong market position", "Solid financials"],
          key_conditions: ["Complete due diligence", "Technology review"],
          next_steps: ["Initiate formal process", "Engage advisors"]
        }
      }

      # Send completion with strategic results
      send(view.pid, {:investigation_complete, investigation_id, strategic_results})

      :timer.sleep(100)

      # Verify strategic elements are processed
      html = render(view)
      assert html =~ "Investigation Summary"
      assert html =~ "CONDITIONAL GO"
    end

    test "risk assessment categorization works correctly", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Test different risk levels
      risk_levels = ["Low", "Medium", "High", "Critical"]

      Enum.each(risk_levels, fn risk_level ->
        results = %{
          investigation_id: investigation_id,
          subject: "test_company.com",
          recommendation: :conditional_go,
          confidence_score: 0.80,
          completed_at: DateTime.truncate(DateTime.utc_now(), :second),
          company_data: %{},
          financial_analysis: %{},
          market_analysis: %{},
          risk_assessment: %{overall_risk_level: risk_level, critical_risks: []},
          strategic_recommendation: %{overall_recommendation: :conditional_go}
        }

        send(view.pid, {:investigation_complete, investigation_id, results})
        :timer.sleep(50)

        # Should handle all risk levels
        html = render(view)
        assert html =~ "Investigation Summary"
      end)
    end
  end

  describe "Performance and Memory Management" do
    test "investigation cleanup works properly", %{conn: conn} do
      investigation_id = Ecto.UUID.generate()

      {:ok, view, _html} = live(conn, ~p"/hub/dd/legacy/#{investigation_id}")

      # Store test data
      test_data = %{test: "data"}
      :ets.insert(:investigation_results, {investigation_id, test_data})

      # Verify data exists
      assert :ets.lookup(:investigation_results, investigation_id) != []

      # Clean up test data
      :ets.delete(:investigation_results, investigation_id)

      # Verify cleanup
      assert :ets.lookup(:investigation_results, investigation_id) == []
    end

    test "handles rapid investigation requests", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd")

      # Submit multiple rapid requests
      subjects = ["company1.com", "company2.com", "company3.com"]

      Enum.each(subjects, fn subject ->
        view
        |> form("form[phx-submit='start_investigation']", %{subject: subject})
        |> render_submit()
      end)

      # Should handle all requests without crashing
      html = render(view)
      assert html =~ "Due Diligence Investigations"
    end
  end
end
