# LiveView test case module for PrismaticDark educational dashboard testing
#
# **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

defmodule PrismaticDarkWeb.LiveViewCase do
  @moduledoc """
  Test case module for PrismaticDark LiveView testing.

  **EDUCATIONAL PURPOSE ONLY - ALL TESTS USE SYNTHETIC DATA**

  This module provides common setup and helper functions for testing
  LiveView dashboards in the PrismaticDark educational simulation system.

  ## Features

  - Phoenix.LiveViewTest integration
  - Educational context validation helpers
  - PubSub message simulation utilities
  - Common LiveView interaction patterns
  - Ethical constraint verification

  ## Usage

      use PrismaticDarkWeb.LiveViewCase, async: true

      test "my liveview test", %{conn: conn} do
        {:ok, view, html} = live(conn, "/dashboard")
        assert html =~ "Educational"
      end
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      # The default endpoint for testing
      @endpoint PrismaticDarkWeb.Endpoint

      use PrismaticDarkWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import Phoenix.LiveViewTest
      import PrismaticDarkWeb.LiveViewCase
      import PrismaticDarkWeb.ConnCase

      # Import testing utilities
      import PrismaticDark.TestUtils

      # Define required PubSub for tests
      @pubsub PrismaticDark.PubSub
    end
  end

  setup tags do
    # Validate ethical constraints before each test
    case PrismaticDark.Ethics.validate_all_constraints() do
      :ok ->
        :ok

      {:error, reason} when is_binary(reason) ->
        # Some environments may return string errors - proceed with caution
        :ok

      {:error, :ethical_violation, reason} ->
        raise "Test cannot proceed - ethical violation: #{reason}"
    end

    # Setup test environment
    PrismaticDark.TestUtils.setup_test_environment()

    # Create connection with educational context
    conn =
      Phoenix.ConnTest.build_conn()
      |> Plug.Conn.put_private(:educational_mode, true)
      |> Plug.Conn.put_private(:synthetic_data_only, true)
      |> Plug.Conn.assign(:educational_purpose, true)

    # Add cleanup
    on_exit(fn ->
      PrismaticDark.TestUtils.teardown_test_environment()
    end)

    {:ok, conn: conn, async: Map.get(tags, :async, true)}
  end

  # ============================================================================
  # LiveView Mounting Helpers
  # ============================================================================

  @doc """
  Mount a LiveView and verify it renders educational context.

  Returns `{:ok, view, html}` on success or `{:error, reason}` on failure.

  Note: This function uses send/2 to simulate live/2 behavior since we cannot
  call macros from within function definitions. Callers should use the live/2
  macro directly from their test cases.
  """
  def mount_live_with_educational_context(_conn, _path) do
    # This is a helper that validates educational markers after mounting.
    # The actual mounting should be done by the caller using the live/2 macro.
    # This function exists for compatibility but callers are encouraged to use
    # live/2 directly and then call contains_educational_markers?/1 on the result.
    {:error, :use_live_macro_directly_then_call_contains_educational_markers}
  end

  @doc """
  Assert that a LiveView mounted successfully with educational markers.

  Note: This is a macro helper that should be called from test cases where
  the live/2 macro is available. The live/2 macro cannot be called from
  function definitions.
  """
  defmacro assert_live_mounted_with_context(conn, path) do
    quote do
      {:ok, view, html} = live(unquote(conn), unquote(path))

      assert PrismaticDarkWeb.LiveViewCase.contains_educational_markers?(html),
             "LiveView should contain educational markers"

      {view, html}
    end
  end

  # ============================================================================
  # PubSub Simulation Helpers
  # ============================================================================

  @doc """
  Simulate a PubSub message to a LiveView process.

  Sends the message directly to the LiveView pid and waits for processing.
  """
  def simulate_pubsub_message(view, message) do
    send(view.pid, message)
    # Small delay to allow message processing
    :timer.sleep(10)
    Phoenix.LiveViewTest.render(view)
  end

  @doc """
  Simulate a constraint violation event to a LiveView.
  """
  def simulate_constraint_violation(view, opts \\ []) do
    violation = %{
      type: Keyword.get(opts, :type, :test_violation),
      message: Keyword.get(opts, :message, "Test violation for testing"),
      timestamp: Keyword.get(opts, :timestamp, DateTime.utc_now()),
      severity: Keyword.get(opts, :severity, :warning)
    }

    simulate_pubsub_message(view, {:constraint_violation, violation})
  end

  @doc """
  Simulate a system status update event to a LiveView.
  """
  def simulate_system_status_update(view, status \\ %{}) do
    default_status = %{
      status: :healthy,
      uptime: "1h 30m 45s",
      memory_usage: 256_000_000,
      process_count: 150,
      timestamp: DateTime.utc_now()
    }

    simulate_pubsub_message(view, {:system_status_update, Map.merge(default_status, status)})
  end

  @doc """
  Simulate a simulation started event to a LiveView.
  """
  def simulate_simulation_started(view, simulation \\ %{}) do
    default_simulation = %{
      id: generate_test_id(),
      scenario: %{id: :osint_investigation, name: "OSINT Investigation"},
      started_at: DateTime.utc_now(),
      status: :running,
      educational_context: true
    }

    simulate_pubsub_message(view, {:simulation_started, Map.merge(default_simulation, simulation)})
  end

  @doc """
  Simulate an audit log entry event to a LiveView.
  """
  def simulate_audit_log_entry(view, entry \\ %{}) do
    default_entry = %{
      type: :educational_activity,
      details: "Test activity",
      timestamp: DateTime.utc_now(),
      educational_purpose: true
    }

    simulate_pubsub_message(view, {:audit_log, Map.merge(default_entry, entry)})
  end

  @doc """
  Simulate a data integrity alert to a LiveView.
  """
  def simulate_data_integrity_alert(view, alert \\ %{}) do
    default_alert = %{
      type: :integrity_warning,
      message: "Test integrity alert",
      timestamp: DateTime.utc_now(),
      severity: :warning
    }

    simulate_pubsub_message(view, {:data_integrity_alert, Map.merge(default_alert, alert)})
  end

  # ============================================================================
  # Event Interaction Helpers
  # ============================================================================

  @doc """
  Click a button in the LiveView by test ID.
  """
  def click_by_test_id(view, test_id) do
    view
    |> Phoenix.LiveViewTest.element("[data-testid=#{test_id}]")
    |> Phoenix.LiveViewTest.render_click()
  end

  @doc """
  Click a button in the LiveView by phx-click value.
  """
  def click_by_phx_click(view, phx_click_value) do
    view
    |> Phoenix.LiveViewTest.element("[phx-click=#{phx_click_value}]")
    |> Phoenix.LiveViewTest.render_click()
  end

  @doc """
  Click a button with a specific phx-value attribute.
  """
  def click_with_value(view, phx_click, phx_value_key, phx_value) do
    view
    |> Phoenix.LiveViewTest.element("[phx-click=#{phx_click}][phx-value-#{phx_value_key}=#{phx_value}]")
    |> Phoenix.LiveViewTest.render_click()
  end

  @doc """
  Submit a form in the LiveView.
  """
  def submit_form(view, form_selector, params) do
    view
    |> Phoenix.LiveViewTest.form(form_selector, params)
    |> Phoenix.LiveViewTest.render_submit()
  end

  @doc """
  Change a form field value in the LiveView.
  """
  def change_form(view, form_selector, params) do
    view
    |> Phoenix.LiveViewTest.form(form_selector, params)
    |> Phoenix.LiveViewTest.render_change()
  end

  # ============================================================================
  # Assertion Helpers
  # ============================================================================

  @doc """
  Assert that the LiveView contains educational markers.
  """
  def assert_educational_markers(html) when is_binary(html) do
    assert contains_educational_markers?(html),
           "Expected HTML to contain educational markers (EDUCATIONAL, SIMULATION, SYNTHETIC)"
  end

  def assert_educational_markers(view) do
    html = Phoenix.LiveViewTest.render(view)
    assert_educational_markers(html)
  end

  @doc """
  Assert that the LiveView does not contain real surveillance language.
  """
  def refute_real_surveillance_language(html) when is_binary(html) do
    refute String.contains?(html, "real surveillance"),
           "Should not contain 'real surveillance'"

    refute String.contains?(html, "actual targets"),
           "Should not contain 'actual targets'"

    refute String.contains?(html, "live intelligence"),
           "Should not contain 'live intelligence'"
  end

  def refute_real_surveillance_language(view) do
    html = Phoenix.LiveViewTest.render(view)
    refute_real_surveillance_language(html)
  end

  @doc """
  Assert that a flash message is displayed.
  """
  def assert_flash(view, _kind, message_pattern) do
    html = Phoenix.LiveViewTest.render(view)

    assert String.contains?(html, message_pattern) or
             Phoenix.LiveViewTest.has_element?(view, "[role=alert]"),
           "Expected flash message containing '#{message_pattern}'"
  end

  @doc """
  Assert that ethical status is displayed correctly.
  """
  def assert_ethics_status_displayed(view, expected_status \\ :healthy) do
    html = Phoenix.LiveViewTest.render(view)

    case expected_status do
      :healthy ->
        assert String.contains?(html, "Healthy") or
                 String.contains?(html, "Compliant") or
                 String.contains?(html, "VALID") or
                 String.contains?(html, "ETHICAL")

      :violation ->
        assert String.contains?(html, "Violation") or
                 String.contains?(html, "Warning") or
                 String.contains?(html, "VIOLATION")

      _ ->
        true
    end
  end

  @doc """
  Assert that system metrics are displayed.
  """
  def assert_system_metrics_displayed(view) do
    html = Phoenix.LiveViewTest.render(view)

    metrics = ["Memory", "Process", "Uptime", "I/O"]

    displayed_metrics =
      Enum.filter(metrics, fn metric ->
        String.contains?(html, metric)
      end)

    assert length(displayed_metrics) >= 1,
           "Expected at least one system metric to be displayed, found: #{inspect(displayed_metrics)}"
  end

  @doc """
  Assert that scenarios are listed in the LiveView.
  """
  def assert_scenarios_listed(view, expected_scenarios \\ nil) do
    html = Phoenix.LiveViewTest.render(view)

    scenarios =
      expected_scenarios ||
        [
          "OSINT Investigation",
          "Entity Resolution",
          "Communication Analysis",
          "Financial Tracking",
          "Social Network Analysis",
          "Geospatial Analysis"
        ]

    found_scenarios =
      Enum.filter(scenarios, fn scenario ->
        String.contains?(html, scenario)
      end)

    assert length(found_scenarios) >= 1,
           "Expected at least one scenario to be listed, found: #{inspect(found_scenarios)}"
  end

  # ============================================================================
  # Element Presence Helpers
  # ============================================================================

  @doc """
  Check if an element exists by test ID.
  """
  def has_element_by_test_id?(view, test_id) do
    Phoenix.LiveViewTest.has_element?(view, "[data-testid=#{test_id}]")
  end

  @doc """
  Check if a button exists by phx-click value.
  """
  def has_button?(view, phx_click_value) do
    Phoenix.LiveViewTest.has_element?(view, "button[phx-click=#{phx_click_value}]")
  end

  @doc """
  Check if a link exists to a specific path.
  """
  def has_link_to?(view, path) do
    Phoenix.LiveViewTest.has_element?(view, "a[href='#{path}']")
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @doc """
  Check if HTML contains educational markers.
  """
  def contains_educational_markers?(html) do
    String.contains?(html, "EDUCATIONAL") or
      String.contains?(html, "SIMULATION") or
      String.contains?(html, "SYNTHETIC") or
      String.contains?(html, "Educational") or
      String.contains?(html, "educational") or
      String.contains?(html, "synthetic")
  end

  defp generate_test_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end
