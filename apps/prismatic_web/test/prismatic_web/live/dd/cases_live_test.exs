defmodule PrismaticWeb.DD.CasesLiveTest do
  @moduledoc """
  Tests for the Due Diligence CasesLive LiveView.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.DD.CaseStore

  @test_cases_dir Path.join(System.tmp_dir!(), "prismatic_dd_liveview_test_#{System.unique_integer()}")

  setup do
    # Create temp directory for tests
    File.mkdir_p!(@test_cases_dir)

    # Override the cases_dir for testing
    Application.put_env(:prismatic_web, :dd_cases_dir, @test_cases_dir)

    on_exit(fn ->
      # Clean up test directory
      File.rm_rf!(@test_cases_dir)
      Application.delete_env(:prismatic_web, :dd_cases_dir)
    end)

    :ok
  end

  describe "index view" do
    test "renders empty state when no cases exist", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/hub/dd/cases")

      assert html =~ "Due Diligence Cases"
      assert html =~ "No cases yet"
      assert html =~ "New Case"
    end

    test "renders cases list when cases exist", %{conn: conn} do
      {:ok, _} = CaseStore.create_case(%{name: "Test Investigation", subject: "Test Corp"})

      {:ok, view, html} = live(conn, ~p"/hub/dd/cases")

      assert html =~ "Test Investigation"
      assert html =~ "Test Corp"
    end

    test "opens create modal when clicking New Case button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases")

      html = view |> element("button", "+ New Case") |> render_click()

      assert html =~ "Create New DD Case"
      assert html =~ "Case Name"
      assert html =~ "Subject"
    end

    test "creates new case via modal form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases")

      # Open modal
      view |> element("button", "+ New Case") |> render_click()

      # Submit form
      view
      |> form("form", %{
        "name" => "New Due Diligence",
        "subject" => "Target Company",
        "subject_type" => "company",
        "tags" => "test, investigation"
      })
      |> render_submit()

      # Should redirect to the new case detail page
      assert_redirected(view, ~r"/hub/dd/cases/\d{4}-\d{2}-\d{2}-new-due-diligence")
    end

    test "displays statistics correctly", %{conn: conn} do
      {:ok, _} = CaseStore.create_case(%{name: "Active Case", subject: "Active"})
      {:ok, metadata} = CaseStore.create_case(%{name: "Completed Case", subject: "Done"})
      {:ok, _} = CaseStore.update_case(metadata.id, %{status: "completed"})

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases")

      assert html =~ "Total Cases"
      # Should show 2 total
      assert html =~ ">2<"
    end
  end

  describe "detail view" do
    test "renders case detail with README tab", %{conn: conn} do
      {:ok, metadata} =
        CaseStore.create_case(%{
          name: "Test Case Detail",
          subject: "Test Subject"
        })

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{metadata.id}")

      assert html =~ "Test Case Detail"
      assert html =~ "Test Subject"
      assert html =~ "README.md"
      assert html =~ "AGENTS.md"
      assert html =~ "CLAUDE.md"
    end

    test "switches between tabs", %{conn: conn} do
      {:ok, metadata} = CaseStore.create_case(%{name: "Tab Test", subject: "Subject"})

      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{metadata.id}")

      # Switch to AGENTS tab
      html = view |> element("button", "AGENTS.md") |> render_click()
      assert html =~ "AGENTS.md"

      # Switch to CLAUDE tab
      html = view |> element("button", "CLAUDE.md") |> render_click()
      assert html =~ "CLAUDE.md"
    end

    test "displays breadcrumb navigation", %{conn: conn} do
      {:ok, metadata} = CaseStore.create_case(%{name: "Breadcrumb Test", subject: "Subject"})

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{metadata.id}")

      assert html =~ "DD Cases"
      assert html =~ "Breadcrumb Test"
    end

    test "redirects to list when case not found", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/non-existent-case-id")

      assert_redirected(view, ~p"/hub/dd/cases")
    end

    test "displays status and risk badges", %{conn: conn} do
      {:ok, metadata} = CaseStore.create_case(%{name: "Badge Test", subject: "Subject"})
      {:ok, _} = CaseStore.update_case(metadata.id, %{status: "completed", risk_level: "low"})

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{metadata.id}")

      assert html =~ "completed"
      assert html =~ "low"
    end

    test "displays tags", %{conn: conn} do
      {:ok, metadata} =
        CaseStore.create_case(%{
          name: "Tag Test",
          subject: "Subject",
          tags: ["fintech", "czech"]
        })

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{metadata.id}")

      assert html =~ "fintech"
      assert html =~ "czech"
    end

    test "renders entities and graph data", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Graph Test Case")
      {:ok, person} = PrismaticDd.create_person("Test Person")
      {:ok, company} = PrismaticDd.create_company("Test Company")

      PrismaticDd.add_entity_to_case(case_data.id, person.id)
      PrismaticDd.add_entity_to_case(case_data.id, company.id)
      PrismaticDd.create_relationship(person.id, company.id, :director_of)

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}")

      assert html =~ "Test Person"
      assert html =~ "Test Company"
      # Check for graph hook and data
      assert html =~ "phx-hook=\"DDEntityGraph\""
      assert html =~ "director_of"
    end
  end

  describe "integration with pre-created test case" do
    setup do
      # Copy the REDACTED test case to our temp directory
      source_dir =
        Path.join([
          Application.app_dir(:prismatic_web),
          "priv/dd_cases/2026-02-05-REDACTED-network"
        ])

      if File.dir?(source_dir) do
        target_dir = Path.join(@test_cases_dir, "2026-02-05-REDACTED-network")
        File.cp_r!(source_dir, target_dir)
        {:ok, case_exists: true}
      else
        {:ok, case_exists: false}
      end
    end

    test "loads and displays REDACTED test case", %{conn: conn, case_exists: case_exists} do
      if case_exists do
        {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/2026-02-05-REDACTED-network")

        assert html =~ "REDACTED Network Analysis"
        assert html =~ "ONE BOND"
        assert html =~ "completed"
        assert html =~ "low"
        assert html =~ "fintech"
      end
    end

    test "displays REDACTED case in list", %{conn: conn, case_exists: case_exists} do
      if case_exists do
        {:ok, _view, html} = live(conn, ~p"/hub/dd/cases")

        assert html =~ "REDACTED Network Analysis"
        assert html =~ "ONE BOND"
      end
    end
  end

  describe "delete case" do
    test "deletes case from list", %{conn: conn} do
      {:ok, metadata} = CaseStore.create_case(%{name: "To Delete", subject: "Subject"})

      {:ok, view, html} = live(conn, ~p"/hub/dd/cases")
      assert html =~ "To Delete"

      # Click delete (with confirmation bypassed in test)
      view
      |> element("button[phx-click='delete_case'][phx-value-id='#{metadata.id}']")
      |> render_click()

      # Case should be removed
      html = render(view)
      refute html =~ "To Delete"
    end
  end
end
