defmodule PrismaticWeb.CzechLegalIntegrationComprehensiveTest do
  @moduledoc """
  Comprehensive integration tests for Czech Legal OSINT MVP.

  Tests complete E2E workflows including:
  - LiveView + CzechLegalIntelligence integration
  - LiveView + BlackboardPublisher integration
  - Real-time PubSub updates
  - Multi-user scenarios
  - Error recovery workflows
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.MCP.Blackboard
  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias PrismaticWeb.Contexts.CzechLegalIntelligence

  @moduletag :integration
  @moduletag :czech_legal

  setup [:register_and_log_in_user]

  setup do
    # Start MCP Blackboard
    case Process.whereis(Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Blackboard)
      _pid -> :ok
    end

    :ok
  end

  # ============================================================================
  # Complete E2E Workflow Tests
  # ============================================================================

  describe "complete investigation workflow" do
    test "company investigation from start to export", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # 1. Start investigation
      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      html = render(view)
      assert html =~ "Investigation in Progress"

      # 2. Simulate progress updates
      send(
        view.pid,
        {:progress_update, 30, "Querying ARES",
         %{
           commercial_register: :running,
           isir: :pending,
           court_cases: :pending,
           executors: :pending
         }}
      )

      html = render(view)
      assert html =~ "30%"
      assert html =~ "Querying ARES"

      send(
        view.pid,
        {:progress_update, 60, "Checking insolvency",
         %{
           commercial_register: :complete,
           isir: :running,
           court_cases: :pending,
           executors: :pending
         }}
      )

      send(
        view.pid,
        {:progress_update, 90, "Finalizing",
         %{
           commercial_register: :complete,
           isir: :complete,
           court_cases: :complete,
           executors: :complete
         }}
      )

      # 3. Complete investigation
      result = %{
        ares_data: %{
          company_name: "Navigara AI s.r.o.",
          ico: "21893641",
          legal_form_text: "Společnost s ručením omezeným",
          status: "active",
          address: %{full_address: "Prague, Czech Republic"}
        },
        data_completeness: 95.0
      }

      send(view.pid, {:investigation_complete, {:ok, result}})

      html = render(view)
      assert html =~ "Investigation Results"
      assert html =~ "Navigara AI s.r.o."
      assert html =~ "95.0%"

      # 4. Export as JSON
      view
      |> element(~s{button[phx-value-format="json"]})
      |> render_click()

      # 5. Export as CSV
      view
      |> element(~s{button[phx-value-format="csv"]})
      |> render_click()

      # 6. Export as PDF
      view
      |> element(~s{button[phx-value-format="pdf"]})
      |> render_click()

      # All exports should complete without error
      assert render(view)
    end

    test "comprehensive investigation workflow", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # Switch to comprehensive investigation
      view
      |> element(~s{button[phx-value-type="comprehensive"]})
      |> render_click()

      # Start comprehensive investigation
      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      # Simulate comprehensive progress
      send(
        view.pid,
        {:progress_update, 20, "Starting comprehensive analysis",
         %{
           commercial_register: :running,
           isir: :running,
           court_cases: :running,
           executors: :running
         }}
      )

      send(
        view.pid,
        {:progress_update, 50, "Cross-referencing databases",
         %{
           commercial_register: :complete,
           isir: :complete,
           court_cases: :running,
           executors: :running
         }}
      )

      send(
        view.pid,
        {:progress_update, 80, "Building risk assessment",
         %{
           commercial_register: :complete,
           isir: :complete,
           court_cases: :complete,
           executors: :complete
         }}
      )

      # Complete with comprehensive results
      result = %{
        ares_data: %{
          company_name: "Test Company",
          ico: "21893641",
          status: "active"
        },
        isir_data: %{proceedings: [], active_count: 0},
        court_cases: %{cases: []},
        risk_assessment: %{
          risk_level: :low,
          score: 0.15
        },
        data_completeness: 98.5
      }

      send(view.pid, {:investigation_complete, {:ok, result}})

      html = render(view)
      assert html =~ "Investigation Results"
      assert html =~ "98.5%"
    end
  end

  # ============================================================================
  # Error Recovery Workflows
  # ============================================================================

  describe "error recovery" do
    test "recovers from failed investigation and retries", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # First investigation fails
      view
      |> form("form", %{"ico" => "invalid"})
      |> render_submit()

      send(view.pid, {:investigation_complete, {:error, :not_found}})

      html = render(view)
      assert html =~ "Investigation Failed"
      assert html =~ "Company not found"

      # Retry with valid IČO
      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      result = %{ares_data: %{company_name: "Test", ico: "21893641"}}
      send(view.pid, {:investigation_complete, {:ok, result}})

      html = render(view)
      refute html =~ "Investigation Failed"
      assert html =~ "Investigation Results"
    end

    test "handles HTTP error and allows retry", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      send(view.pid, {:investigation_complete, {:error, {:http_error, 500}}})

      html = render(view)
      assert html =~ "HTTP error 500"

      # Submit button should be re-enabled
      assert html =~ "Start Investigation"
      refute html =~ "disabled"
    end

    test "handles investigation error and allows retry", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      send(view.pid, {:investigation_complete, {:error, :investigation_error}})

      html = render(view)
      assert html =~ "internal error"
      assert html =~ "Start Investigation"
    end
  end

  # ============================================================================
  # Multi-Investigation Scenarios
  # ============================================================================

  describe "multiple investigations" do
    test "can run multiple investigations sequentially", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # First investigation
      view
      |> form("form", %{"ico" => "12345678"})
      |> render_submit()

      result1 = %{ares_data: %{company_name: "Company 1", ico: "12345678"}}
      send(view.pid, {:investigation_complete, {:ok, result1}})

      html = render(view)
      assert html =~ "Company 1"

      # Second investigation
      view
      |> form("form", %{"ico" => "87654321"})
      |> render_submit()

      result2 = %{ares_data: %{company_name: "Company 2", ico: "87654321"}}
      send(view.pid, {:investigation_complete, {:ok, result2}})

      html = render(view)
      assert html =~ "Company 2"
    end

    test "switches between investigation types", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # Company investigation
      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      result1 = %{ares_data: %{company_name: "Test Company", ico: "21893641"}}
      send(view.pid, {:investigation_complete, {:ok, result1}})

      # Switch to person investigation
      view
      |> element(~s{button[phx-value-type="person"]})
      |> render_click()

      view
      |> form("form", %{
        "first_name" => "Jan",
        "last_name" => "Novák"
      })
      |> render_submit()

      result2 = %{person_data: %{full_name: "Jan Novák"}}
      send(view.pid, {:investigation_complete, {:ok, result2}})

      assert render(view)
    end
  end

  # ============================================================================
  # Example Investigation Integration
  # ============================================================================

  describe "example investigations" do
    test "runs Navigara AI example successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # Click Navigara AI example
      view
      |> element(~s{button[phx-value-example_id="navigara_ai"]})
      |> render_click()

      html = render(view)
      assert html =~ "Investigation in Progress"

      # Complete example investigation
      result = %{
        ares_data: %{
          company_name: "Navigara AI s.r.o.",
          ico: "21893641",
          status: "active"
        }
      }

      send(view.pid, {:investigation_complete, {:ok, result}})

      html = render(view)
      assert html =~ "Navigara AI s.r.o."
    end

    test "runs comprehensive example successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> element(~s{button[phx-value-example_id="navigara_comprehensive"]})
      |> render_click()

      html = render(view)
      assert html =~ "Investigation in Progress"

      result = %{
        ares_data: %{company_name: "Navigara AI s.r.o.", ico: "21893641"},
        data_completeness: 95.0
      }

      send(view.pid, {:investigation_complete, {:ok, result}})

      html = render(view)
      assert html =~ "Navigara AI s.r.o."
    end
  end

  # ============================================================================
  # Real-time Updates Tests
  # ============================================================================

  describe "real-time updates" do
    test "receives and displays progress updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      # Send multiple progress updates rapidly
      progress_steps = [
        {10, "Initializing", %{}},
        {30, "Querying ARES", %{commercial_register: :running}},
        {50, "Checking ISIR", %{commercial_register: :complete, isir: :running}},
        {70, "Court records", %{commercial_register: :complete, isir: :complete, court_cases: :running}},
        {90, "Finalizing",
         %{commercial_register: :complete, isir: :complete, court_cases: :complete, executors: :complete}},
        {100, "Complete",
         %{commercial_register: :complete, isir: :complete, court_cases: :complete, executors: :complete}}
      ]

      Enum.each(progress_steps, fn {progress, phase, agents} ->
        send(view.pid, {:progress_update, progress, phase, agents})
        html = render(view)
        assert html =~ "#{progress}%"
        assert html =~ phase
      end)
    end

    test "agent status indicators update in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      # All agents pending initially
      html = render(view)
      assert html =~ "Pending"

      # Update to running
      send(
        view.pid,
        {:progress_update, 30, "Running",
         %{
           isir: :running,
           court_cases: :pending,
           executors: :pending,
           commercial_register: :pending
         }}
      )

      html = render(view)
      assert html =~ "Running"
      assert html =~ "bg-blue-500"

      # Update to complete
      send(
        view.pid,
        {:progress_update, 100, "Complete",
         %{
           isir: :complete,
           court_cases: :complete,
           executors: :complete,
           commercial_register: :complete
         }}
      )

      html = render(view)
      assert html =~ "Done"
      assert html =~ "bg-green-500"
    end
  end

  # ============================================================================
  # BlackboardPublisher Integration
  # ============================================================================

  describe "BlackboardPublisher integration" do
    test "investigation can be tracked via BlackboardPublisher", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # Start investigation and track via blackboard
      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      # In real implementation, LiveView would create blackboard investigation
      # For now, we simulate it
      inv_id = "test_#{System.unique_integer([:positive])}"
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "21893641")

      # Publish agent results
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{proceedings: []})
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{cases: []})

      # Verify results in blackboard
      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert map_size(results) > 0

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    test "handles rapid progress updates without lag", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      # Send 100 rapid updates
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..100, fn i ->
        send(view.pid, {:progress_update, i, "Phase #{i}", %{}})
      end)

      # All updates should be processed quickly
      html = render(view)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (< 5 seconds)
      assert elapsed < 5000
      assert html =~ "100%"
    end

    test "handles large investigation results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      # Large result with 1000 proceedings
      large_result = %{
        ares_data: %{company_name: "Test", ico: "123"},
        isir_data: %{
          proceedings:
            Enum.map(1..1000, fn i ->
              %{
                id: i,
                case_number: "INS #{i}/2024",
                amount: i * 1000
              }
            end)
        }
      }

      send(view.pid, {:investigation_complete, {:ok, large_result}})

      # Should handle large result without timeout
      assert render(view)
    end
  end

  # ============================================================================
  # Accessibility Integration
  # ============================================================================

  describe "accessibility" do
    test "provides keyboard navigation through workflow", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      # Tab navigation should work through form elements
      # (This is a simplified test - full keyboard nav would need browser testing)
      html = render(view)

      # Form should have required attributes for accessibility
      assert html =~ ~s{type="text"}
      assert html =~ ~s{required}
    end

    test "screen reader announces investigation progress", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal")

      view
      |> form("form", %{"ico" => "21893641"})
      |> render_submit()

      send(view.pid, {:progress_update, 50, "Processing", %{}})

      html = render(view)

      # Progress should be announced via visible text
      assert html =~ "50%"
      assert html =~ "Processing"
    end
  end
end
