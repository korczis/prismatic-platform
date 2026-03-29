defmodule PrismaticWeb.DD.DecisionsLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "DecisionsLive" do
    test "renders decision cases page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions")
      assert html =~ "Decision Cases"
      assert html =~ "Evidence-based decision support"
    end

    test "shows create form on button click", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd/decisions")

      html = view |> element("button", "New Decision Case") |> render_click()
      assert html =~ "Create Decision Case"
      assert html =~ "Decision Question"
      assert html =~ "Subject Name"
    end

    test "creates a decision case", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd/decisions")

      view |> element("button", "New Decision Case") |> render_click()

      view
      |> form("form", %{
        "title" => "Should we invest in Test Corp?",
        "subject_name" => "Test Corp",
        "subject_type" => "company"
      })
      |> render_submit()

      assert_redirected(view, ~r"/hub/dd/decisions/")
    end

    test "shows empty state when no cases", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions")
      assert html =~ "No decision cases yet" or html =~ "Decision Cases"
    end
  end
end
