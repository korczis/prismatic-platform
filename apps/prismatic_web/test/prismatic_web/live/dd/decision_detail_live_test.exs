defmodule PrismaticWeb.DD.DecisionDetailLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticDd.DecisionEngine

  setup do
    {:ok, dc} =
      DecisionEngine.create_case(%{
        title: "Test decision case for LiveView",
        subject_name: "Test Entity",
        subject_type: "company"
      })

    %{decision_case: dc}
  end

  describe "DecisionDetailLive" do
    test "renders decision case detail", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{dc.id}")
      assert html =~ dc.title
      assert html =~ dc.subject_name
      assert html =~ "open"
    end

    test "shows add evidence form", %{conn: conn, decision_case: dc} do
      {:ok, view, _html} = live(conn, "/hub/dd/decisions/#{dc.id}")

      html = view |> element("button", "+ Add Evidence") |> render_click()
      assert html =~ "Add Evidence"
      assert html =~ "Category"
      assert html =~ "Direction"
    end

    test "adds evidence item", %{conn: conn, decision_case: dc} do
      {:ok, view, _html} = live(conn, "/hub/dd/decisions/#{dc.id}")

      view |> element("button", "+ Add Evidence") |> render_click()

      view
      |> form("form[phx-submit=add_evidence]", %{
        "title" => "Test evidence item",
        "category" => "legal",
        "direction" => "negative",
        "reliability" => "0.8"
      })
      |> render_submit()

      html = render(view)
      assert html =~ "Evidence added"
    end

    test "generates hypotheses", %{conn: conn, decision_case: dc} do
      {:ok, view, _html} = live(conn, "/hub/dd/decisions/#{dc.id}")

      view |> element("button", "Generate Hypotheses") |> render_click()

      html = render(view)
      assert html =~ "Generated"
    end

    test "switches panels", %{conn: conn, decision_case: dc} do
      {:ok, view, _html} = live(conn, "/hub/dd/decisions/#{dc.id}")

      html = view |> element("button", "Evidence") |> render_click()
      assert html =~ "No evidence items yet"

      html = view |> element("button", "Hypotheses") |> render_click()
      assert html =~ "No hypotheses generated"

      html = view |> element("button", "Scorecard") |> render_click()
      assert html =~ "No scorecard yet"
    end

    test "handles non-existent case", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{Ecto.UUID.generate()}")
      assert html =~ "not found" or html =~ "Not Found"
    end
  end
end
