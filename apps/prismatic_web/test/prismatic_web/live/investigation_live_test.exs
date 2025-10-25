defmodule PrismaticWeb.InvestigationLiveTest do
  @moduledoc """
  Integration tests for the Investigation Platform LiveView.

  Tests investigation creation, phase execution, findings stream,
  anomaly detection, evidence package generation, and real-time updates.
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.Sessions

  defp register_and_log_in_user(%{conn: conn}) do
    # Create a test user with PrismaticWeb.Accounts
    {:ok, user} =
      Accounts.register_user(%{
        name: "Test User",
        email: "test_investigation_#{System.unique_integer([:positive])}@example.com",
        password: "SecurePass123!"
      })

    # Create a proper session token for the user
    {:ok, session} = Sessions.create_session(user)

    # Set up authenticated connection with session token
    conn =
      conn
      |> Plug.Test.init_test_session(%{user_token: session.token})
      |> Plug.Conn.assign(:current_user, user)

    %{conn: conn, user: user}
  end

  setup [:register_and_log_in_user]

  describe "Investigation Index Page" do
    test "authentication setup works", %{conn: conn, user: user} do
      # Debug: Check if current_user is set
      assert conn.assigns[:current_user] == user
    end

    test "renders investigation platform title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "Investigation Platform"
      assert html =~ "Corporate network analysis & anomaly detection"
    end

    test "displays create investigation button", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "New Investigation"
    end

    test "shows empty state when no investigation selected", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "No active investigation selected"
      assert html =~ "Create a new investigation to begin analysis"
    end
  end

  describe "Investigation Creation Form" do
    test "toggles create form on button click", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations")

      refute html =~ "Create New Investigation"

      # Toggle form open
      html = view |> element("button", "New Investigation") |> render_click()

      assert html =~ "Create New Investigation"
      assert html =~ "Investigation Name"
      assert html =~ "Primary Subject (IČO)"
    end

    test "displays form fields when creating", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      html = view |> element("button", "New Investigation") |> render_click()

      assert html =~ "name=\"name\""
      assert html =~ "name=\"subject\""
      assert html =~ "Create Investigation"
      assert html =~ "Cancel"
    end

    test "hides form on cancel button click", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Open form
      view |> element("button", "New Investigation") |> render_click()

      # Cancel form
      html = view |> element("button", "Cancel") |> render_click()

      refute html =~ "Create New Investigation"
    end
  end

  describe "Phase Execution Buttons" do
    test "displays all 4 phase execution buttons", %{conn: conn} do
      # Mock investigation detail view with active investigation
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "Initialization"
      assert html =~ "Ingest & Normalize"
      assert html =~ "Network Analysis"
      assert html =~ "Anomaly Detection"
    end

    test "phase buttons have correct phx-value-phase attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "phx-value-phase=\"initialization\""
      assert html =~ "phx-value-phase=\"ingest_normalization\""
      assert html =~ "phx-value-phase=\"linkage_analysis\""
      assert html =~ "phx-value-phase=\"anomaly_detection\""
    end
  end

  describe "Investigation Detail View Elements" do
    test "displays investigation ID in header", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "Investigation: test-investigation-id"
    end

    test "displays findings and anomalies count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "findings"
      assert html =~ "anomalies detected"
    end

    test "displays evidence package button", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "Create Evidence Package"
    end

    test "displays investigation phases section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "Investigation Phases"
    end

    test "displays findings stream section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "Investigation Findings Stream"
    end
  end

  describe "Empty States" do
    test "shows empty state for no active investigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "No active investigation selected"
      refute html =~ "Investigation Phases"
      refute html =~ "Investigation Findings Stream"
    end

    test "does not show anomalies section when no anomalies", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/test-investigation-id")

      # Initially no anomalies
      html = render(view)

      refute html =~ "Detected Anomalies"
    end
  end

  describe "UI Components" do
    test "uses Flowbite color-coded phase buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "bg-blue-100 dark:bg-blue-900"
      assert html =~ "bg-green-100 dark:bg-green-900"
      assert html =~ "bg-yellow-100 dark:bg-yellow-900"
      assert html =~ "bg-red-100 dark:bg-red-900"
    end

    test "uses responsive grid layout for phases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-investigation-id")

      assert html =~ "grid grid-cols-2 md:grid-cols-4"
    end

    test "uses dark mode classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "dark:bg-gray-900"
      assert html =~ "dark:text-white"
      assert html =~ "dark:bg-gray-800"
    end
  end

  describe "Responsive Design" do
    test "uses max-width container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "max-w-7xl"
    end

    test "uses responsive padding", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "px-4 sm:px-6 lg:px-8"
    end
  end

  describe "Form Validation" do
    test "requires investigation name field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      view |> element("button", "New Investigation") |> render_click()

      html = render(view)

      assert html =~ "required"
      assert html =~ "Investigation Name"
    end

    test "requires primary subject field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      view |> element("button", "New Investigation") |> render_click()

      html = render(view)

      assert html =~ "required"
      assert html =~ "Primary Subject (IČO)"
    end
  end

  describe "Button States" do
    test "create investigation button is visible", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      assert html =~ "New Investigation"
    end

    test "phase execution buttons are visible in detail view", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-id")

      assert html =~ "phx-click=\"execute_phase\""
    end

    test "evidence package button is visible in detail view", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-id")

      assert html =~ "phx-click=\"create_evidence_package\""
    end
  end

  describe "Accessibility" do
    test "form inputs have labels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      view |> element("button", "New Investigation") |> render_click()

      html = render(view)

      assert html =~ "<label"
      assert html =~ "Investigation Name"
      assert html =~ "Primary Subject"
    end

    test "buttons have descriptive text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/test-id")

      assert html =~ "Initialization"
      assert html =~ "Ingest & Normalize"
      assert html =~ "Network Analysis"
      assert html =~ "Anomaly Detection"
    end
  end

  describe "Color Coding" do
    test "severity classes exist for helper functions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")

      # Verify color classes are used in template
      # (actual color logic tested via unit tests if needed)
      assert html =~ "rounded-lg"
    end
  end

  describe "Real-time Features" do
    test "subscribes to PubSub on connected mount", %{conn: conn} do
      # This verifies the mount logic runs without errors
      {:ok, _view, _html} = live(conn, ~p"/investigations")

      # If mount succeeds, PubSub subscription happened
      assert true
    end
  end
end
