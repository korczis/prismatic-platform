defmodule PrismaticWeb.AdapterCreationLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :live_view

  describe "Adapter Creation Wizard" do
    test "displays initial wizard state correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Verify page title
      assert html =~ "Create New Adapter"

      # Verify breadcrumb navigation
      assert html =~ "Home"
      assert html =~ "New Adapter"

      # Verify step progress
      assert html =~ "Step 1 of 4"

      # Verify progress bar with step labels
      assert html =~ "Basic Info"
      assert html =~ "Adapter Type"
      assert html =~ "Configuration"
      assert html =~ "Review"

      # Verify wizard form container
      assert html =~ ~s(id="adapter-creation-form")
      assert html =~ ~s(phx-hook="AdapterCreationForm")

      # Verify step 1 content (Basic Info)
      assert html =~ "Adapter Name"
      assert html =~ "Description"
      assert html =~ "Choose a unique name that describes the adapter's purpose"

      # Verify navigation buttons
      assert html =~ "Cancel"
      assert html =~ "Next"
    end

    test "validates required fields on step 1", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Try to proceed without filling required fields
      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      # Should stay on step 1 and show validation errors
      assert html =~ "Step 1 of 4"
      assert html =~ "can't be blank" or html =~ "is required"
    end

    test "proceeds to step 2 with valid step 1 data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Fill out step 1 form
      view
      |> form("form", %{
        "adapter_name" => "test-adapter",
        "description" => "Test adapter description"
      })
      |> render_change()

      # Click next
      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      # Should advance to step 2
      assert html =~ "Step 2 of 4"
      assert html =~ "Adapter Type"
    end

    test "allows navigation back to previous step", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Fill step 1 and advance to step 2
      view
      |> form("form", %{
        "adapter_name" => "test-adapter",
        "description" => "Test adapter description"
      })
      |> render_change()

      view
      |> element("button[phx-click='next_step']")
      |> render_click()

      # Verify we're on step 2
      html = render(view)
      assert html =~ "Step 2 of 4"

      # Go back to step 1
      html =
        view
        |> element("button[phx-click='previous_step']")
        |> render_click()

      # Should be back on step 1 with data preserved
      assert html =~ "Step 1 of 4"
      assert html =~ "test-adapter"
    end

    test "displays adapter type selection on step 2", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Advance to step 2
      advance_to_step(view, 2)

      html = render(view)

      # Verify step 2 content
      assert html =~ "Step 2 of 4"
      assert html =~ "Select Adapter Type"
      assert html =~ "ETS Cache"
      assert html =~ "PostgreSQL Database"
      assert html =~ "Meilisearch"
      assert html =~ "KuzuDB Graph"
    end

    test "displays configuration form on step 3", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Advance to step 3
      advance_to_step(view, 3)

      html = render(view)

      # Verify step 3 content
      assert html =~ "Step 3 of 4"
      assert html =~ "Configuration"
    end

    test "displays review and confirmation on step 4", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Advance to step 4
      advance_to_step(view, 4)

      html = render(view)

      # Verify step 4 content
      assert html =~ "Step 4 of 4"
      assert html =~ "Review"
      assert html =~ "Create Adapter"
    end

    test "handles cancel action correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Click cancel button
      view
      |> element("button[phx-click='cancel_creation']")
      |> render_click()

      # Should redirect back to adapters list
      assert_redirected(view, "/adapters")
    end

    test "validates adapter type selection on step 2", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Advance to step 2
      advance_to_step(view, 2)

      # Try to proceed without selecting adapter type
      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      # Should stay on step 2 with validation error
      assert html =~ "Step 2 of 4"
      assert html =~ "Please select an adapter type"
    end

    test "shows connection test for database adapters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Advance to step 2 and select database adapter
      advance_to_step(view, 2)

      view
      |> element("input[value='ecto']")
      |> render_click()

      # Advance to step 3
      view
      |> element("button[phx-click='next_step']")
      |> render_click()

      html = render(view)

      # Should show connection test option
      assert html =~ "Test Connection"
      assert html =~ "Database URL"
    end

    test "preserves form data across steps", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Fill step 1
      view
      |> form("form", %{
        "adapter_name" => "persistent-test",
        "description" => "Data persistence test"
      })
      |> render_change()

      # Advance to step 2
      view
      |> element("button[phx-click='next_step']")
      |> render_click()

      # Go back to step 1
      view
      |> element("button[phx-click='previous_step']")
      |> render_click()

      html = render(view)

      # Data should be preserved
      assert html =~ "persistent-test"
      assert html =~ "Data persistence test"
    end

    test "handles form errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Submit form with invalid data
      view
      |> form("form", %{
        # Invalid: empty name
        "adapter_name" => "",
        "description" => ""
      })
      |> render_submit()

      html = render(view)

      # Should show error messages
      assert html =~ "can't be blank" or html =~ "is required"

      # Should stay on current step
      assert html =~ "Step 1 of 4"
    end
  end

  describe "Wizard Accessibility" do
    test "includes proper ARIA labels and roles", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Check for accessibility attributes
      assert html =~ ~s(aria-label="Breadcrumb")
      assert html =~ ~s(role=) or html =~ ~s(aria-)
    end

    test "supports keyboard navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Test form can be filled via keyboard events
      view
      |> element("input[name='adapter_name']")
      |> render_hook("keydown", %{"key" => "Tab"})

      # Should not crash and maintain form state
      html = render(view)
      assert html =~ "Step 1 of 4"
    end
  end

  describe "Wizard JavaScript Integration" do
    test "includes AdapterCreationForm hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Verify the JavaScript hook is attached
      assert html =~ ~s(phx-hook="AdapterCreationForm")
    end

    test "maintains focus management", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Advance to next step
      advance_to_step(view, 2)

      # The hook should manage focus appropriately
      # (This would require browser testing for full validation)
      html = render(view)
      assert html =~ "Step 2 of 4"
    end
  end

  describe "Wizard Performance" do
    test "loads initial state quickly", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, ~p"/adapters/new")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load within reasonable time (1 second)
      assert load_time < 1000
    end

    test "handles step transitions efficiently", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      start_time = System.monotonic_time(:millisecond)

      # Fill form and advance through steps
      advance_to_step(view, 4)

      end_time = System.monotonic_time(:millisecond)
      transition_time = end_time - start_time

      # Should complete all transitions within reasonable time
      assert transition_time < 2000
    end
  end

  # Helper function to advance to a specific step
  defp advance_to_step(view, target_step) when target_step > 1 do
    # Fill step 1
    view
    |> form("form", %{
      "adapter_name" => "test-adapter",
      "description" => "Test description"
    })
    |> render_change()

    # Advance to step 2
    view
    |> element("button[phx-click='next_step']")
    |> render_click()

    if target_step > 2 do
      # Select adapter type for step 2
      view
      |> element("input[value='ets']")
      |> render_click()

      # Advance to step 3
      view
      |> element("button[phx-click='next_step']")
      |> render_click()

      if target_step > 3 do
        # Complete step 3 configuration
        view
        |> element("button[phx-click='next_step']")
        |> render_click()
      end
    end
  end

  defp advance_to_step(view, 1), do: view
end
