defmodule PrismaticWeb.Investigation.CasesLiveTest do
  @moduledoc """
  Tests for Investigation Cases List LiveView

  Coverage:
  - Component lifecycle (mount, handle_params)
  - User interactions (create case, filter, paginate)
  - Real-time updates via PubSub
  - Error handling
  - Mobile responsiveness elements

  QA SQUAD - Wave 3 Testing
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Prismatic.InvestigationsFixtures

  alias Prismatic.Investigations

  setup [:register_and_log_in_user]

  describe "mount/3" do
    test "displays empty state when no cases exist", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/investigations/cases")

      assert html =~ "Investigation Cases"
      assert html =~ "No cases found"
      assert has_element?(view, "button", "New Case")
    end

    test "displays cases list when cases exist", %{conn: conn} do
      case1 = case_fixture(%{identifier: "test@example.com", identifier_type: :email})
      case2 = case_fixture(%{identifier: "12345678", identifier_type: :ico})

      {:ok, _view, html} = live(conn, ~p"/investigations/cases")

      assert html =~ "test@example.com"
      assert html =~ "12345678"
      assert html =~ "email"
      assert html =~ "ico"
    end

    test "subscribes to PubSub for real-time updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      # Create a new case and broadcast update
      {:ok, new_case} =
        Investigations.create_case(%{
          identifier: "new@example.com",
          identifier_type: :email
        })

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:case_created, new_case}
      )

      # Wait for real-time update
      assert render(view) =~ "new@example.com"
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      assert view.assigns.page_title == "Investigation Cases"
      assert view.assigns.loading == false
      assert view.assigns.show_form == false
      assert view.assigns.filter_status == nil
      assert view.assigns.filter_priority == nil
      assert view.assigns.page == 1
      assert view.assigns.page_size == 25
    end
  end

  describe "handle_params/3" do
    test "applies status filter from URL params", %{conn: conn} do
      case_fixture(%{identifier: "active@example.com", status: :active})
      case_fixture(%{identifier: "archived@example.com", status: :archived})

      {:ok, _view, html} = live(conn, ~p"/investigations/cases?status=active")

      assert html =~ "active@example.com"
      refute html =~ "archived@example.com"
    end

    test "applies priority filter from URL params", %{conn: conn} do
      case_fixture(%{identifier: "high@example.com", priority: :high})
      case_fixture(%{identifier: "low@example.com", priority: :low})

      {:ok, _view, html} = live(conn, ~p"/investigations/cases?priority=high")

      assert html =~ "high@example.com"
      refute html =~ "low@example.com"
    end

    test "applies pagination from URL params", %{conn: conn} do
      # Create 30 cases (page_size is 25)
      for i <- 1..30 do
        case_fixture(%{identifier: "case#{i}@example.com"})
      end

      {:ok, _view, html} = live(conn, ~p"/investigations/cases?page=2")

      # Should show cases 26-30 on page 2
      assert html =~ "case26@example.com"
      refute html =~ "case1@example.com"
    end

    test "combines multiple filters", %{conn: conn} do
      case_fixture(%{
        identifier: "target@example.com",
        status: :active,
        priority: :high
      })

      case_fixture(%{
        identifier: "other@example.com",
        status: :active,
        priority: :low
      })

      {:ok, _view, html} =
        live(conn, ~p"/investigations/cases?status=active&priority=high")

      assert html =~ "target@example.com"
      refute html =~ "other@example.com"
    end
  end

  describe "handle_event/3 - new_case" do
    test "shows case creation form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      refute has_element?(view, "form")

      view |> element("button", "New Case") |> render_click()

      assert has_element?(view, "form")
      assert has_element?(view, "input[name='identifier']")
      assert has_element?(view, "select[name='identifier_type']")
    end
  end

  describe "handle_event/3 - cancel_form" do
    test "hides case creation form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      # Show form first
      view |> element("button", "New Case") |> render_click()
      assert has_element?(view, "form")

      # Cancel form
      view |> element("button", "Cancel") |> render_click()
      refute has_element?(view, "form")
    end
  end

  describe "handle_event/3 - create_case" do
    test "creates case successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view |> element("button", "New Case") |> render_click()

      view
      |> form("form", %{
        "identifier" => "success@example.com",
        "identifier_type" => "email",
        "priority" => "high"
      })
      |> render_submit()

      assert_patched(view, ~p"/investigations/cases")

      html = render(view)
      assert html =~ "success@example.com"
      assert html =~ "Case created successfully"
    end

    test "displays error on invalid input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view |> element("button", "New Case") |> render_click()

      view
      |> form("form", %{
        # Empty identifier (invalid)
        "identifier" => "",
        "identifier_type" => "email"
      })
      |> render_submit()

      assert render(view) =~ "Failed to create case"
    end

    test "hides form after successful creation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view |> element("button", "New Case") |> render_click()

      view
      |> form("form", %{
        "identifier" => "hide@example.com",
        "identifier_type" => "email"
      })
      |> render_submit()

      refute has_element?(view, "form")
    end
  end

  describe "handle_event/3 - filter_status" do
    test "updates URL with status filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view
      |> element("select[name='status-filter']")
      |> render_change(%{"status" => "active"})

      assert_patched(view, ~p"/investigations/cases?status=active&page=1")
    end

    test "resets page to 1 when changing filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases?page=3")

      view
      |> element("select[name='status-filter']")
      |> render_change(%{"status" => "archived"})

      assert_patched(view, ~p"/investigations/cases?status=archived&page=1")
    end
  end

  describe "handle_event/3 - filter_priority" do
    test "updates URL with priority filter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view
      |> element("select[name='priority-filter']")
      |> render_change(%{"priority" => "urgent"})

      assert_patched(view, ~p"/investigations/cases?priority=urgent&page=1")
    end
  end

  describe "real-time updates" do
    test "updates case list when case is updated", %{conn: conn} do
      case_record = case_fixture(%{identifier: "update@example.com"})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      # Update case
      {:ok, updated_case} =
        Investigations.update_case(case_record, %{
          status: :completed
        })

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:case_updated, updated_case}
      )

      # Verify real-time update
      assert render(view) =~ "completed"
    end

    test "removes deleted case from list", %{conn: conn} do
      case_record = case_fixture(%{identifier: "delete@example.com"})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      assert render(view) =~ "delete@example.com"

      # Delete case
      {:ok, _deleted} = Investigations.delete_case(case_record)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:case_deleted, case_record.id}
      )

      # Verify case removed
      refute render(view) =~ "delete@example.com"
    end
  end

  describe "pagination" do
    test "displays pagination controls when needed", %{conn: conn} do
      # Create 30 cases (page_size is 25)
      for i <- 1..30 do
        case_fixture(%{identifier: "page#{i}@example.com"})
      end

      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      assert has_element?(view, "nav[aria-label='Pagination']")
      assert has_element?(view, "a", "Next")
    end

    test "navigates to next page", %{conn: conn} do
      for i <- 1..30 do
        case_fixture(%{identifier: "nav#{i}@example.com"})
      end

      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view |> element("a", "Next") |> render_click()

      assert_patched(view, ~p"/investigations/cases?page=2")
      assert render(view) =~ "nav26@example.com"
    end
  end

  describe "mobile responsiveness" do
    test "includes Flowbite responsive classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/cases")

      # Check for responsive table classes
      assert html =~ "overflow-x-auto"
      assert html =~ "sm:"
      assert html =~ "md:"
      assert html =~ "lg:"
    end

    test "includes mobile-friendly button layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/cases")

      assert html =~ "flex"
      assert html =~ "justify-between"
    end
  end

  describe "error handling" do
    test "handles database errors gracefully", %{conn: conn} do
      # Simulate database error by using invalid filter
      {:ok, view, _html} = live(conn, ~p"/investigations/cases?status=invalid")

      # Should not crash, should display error message
      html = render(view)
      assert html =~ "Investigation Cases"
    end

    test "handles concurrent case creation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations/cases")

      view |> element("button", "New Case") |> render_click()

      # Submit form twice rapidly
      form_data = %{
        "identifier" => "concurrent@example.com",
        "identifier_type" => "email"
      }

      view |> form("form", form_data) |> render_submit()
      view |> form("form", form_data) |> render_submit()

      # Should handle gracefully (duplicate key error or success)
      html = render(view)
      assert html =~ "Investigation Cases"
    end
  end

  describe "accessibility" do
    test "includes ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/cases")

      assert html =~ "aria-label"
    end

    test "includes semantic HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations/cases")

      assert html =~ "<table"
      assert html =~ "<thead"
      assert html =~ "<tbody"
    end
  end
end
