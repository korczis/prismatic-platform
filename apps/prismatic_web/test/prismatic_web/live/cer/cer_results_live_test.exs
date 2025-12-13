defmodule PrismaticWeb.CerResultsLiveTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias PrismaticCer.Reports

  setup do
    # Create test reports
    {:ok, report1} =
      Reports.create_report(%{
        case_id: "TEST-001",
        audit_type: "supplier_vetting",
        html_report: "<h1>Test Report 1</h1>",
        ico: "28536495",
        metadata: %{test: true}
      })

    {:ok, report2} =
      Reports.create_report(%{
        case_id: "TEST-002",
        audit_type: "employee_screening",
        html_report: "<h1>Test Report 2</h1>",
        metadata: %{test: true}
      })

    %{report1: report1, report2: report2}
  end

  describe "mount and render" do
    test "displays list of reports", %{conn: conn, report1: report1, report2: report2} do
      {:ok, view, html} = live(conn, ~p"/cer/results")

      assert html =~ "CER Výsledky Šetření"
      assert html =~ report1.case_id
      assert html =~ report2.case_id
      assert html =~ "28536495"
    end

    test "displays empty state when no reports", %{conn: conn} do
      # Delete all reports
      Reports.list_reports() |> Enum.each(&Reports.delete_report(&1.id))

      {:ok, _view, html} = live(conn, ~p"/cer/results")

      assert html =~ "Žádné výsledky"
    end
  end

  describe "report detail" do
    test "displays report detail when clicking on report", %{conn: conn, report1: report1} do
      {:ok, view, _html} = live(conn, ~p"/cer/results")

      # Click on report link
      html =
        view
        |> element("a", "Zobrazit")
        |> render_click()

      assert html =~ report1.case_id
      assert html =~ "Test Report 1"
    end

    test "shows error when report not found", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cer/results/non-existent-id")

      assert html =~ "Zpráva nenalezena"
    end

    test "can navigate back to list from detail", %{conn: conn, report1: report1} do
      {:ok, view, _html} = live(conn, ~p"/cer/results/#{report1.id}")

      # Click back button
      html =
        view
        |> element("button", "Zpět na seznam")
        |> render_click()

      assert html =~ "CER Výsledky Šetření"
      assert html =~ report1.case_id
    end
  end

  describe "audit type badges" do
    test "displays correct badge for supplier vetting", %{conn: conn, report1: _report1} do
      {:ok, _view, html} = live(conn, ~p"/cer/results")

      assert html =~ "Prověření dodavatele"
      assert html =~ "bg-blue-100"
    end

    test "displays correct badge for employee screening", %{conn: conn, report2: _report2} do
      {:ok, _view, html} = live(conn, ~p"/cer/results")

      assert html =~ "Prověření zaměstnance"
      assert html =~ "bg-green-100"
    end
  end
end
