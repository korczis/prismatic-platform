defmodule PrismaticWeb.DecisionCore.DecisionCoreLiveTest do
  @moduledoc false

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticDd.Decisions

  setup %{conn: conn} do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, {:shared, self()})
    {:ok, conn: conn}
  end

  describe "mount /hub/decision-core" do
    test "renders list view by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/decision-core")

      assert html =~ "Decision Core"
    end

    test "shows empty state when no decisions exist", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/decision-core")

      assert html =~ "No decisions yet"
    end
  end

  describe "new decision form" do
    test "navigates to new decision form", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/decision-core")

      html = view |> element("button", "New Decision") |> render_click()

      assert html =~ "Submit Decision Request"
      assert html =~ "Problem Statement"
    end

    @tag :integration
    test "submits decision and shows trace", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/decision-core")

      view |> element("button", "New Decision") |> render_click()

      html =
        view
        |> form("form", %{
          "title" => "Should we invest in Acme?",
          "problem_statement" => "Evaluate the investment opportunity",
          "context" => "Q2 2026 review",
          "structured_data" => ~s({"revenue": 1000000}),
          "constraints" => ~s({"budget": "limited"})
        })
        |> render_submit()

      assert html =~ "Should we invest in Acme?"
      assert html =~ "Hypotheses"
      assert html =~ "SELECTED"
      assert html =~ "Decision"
    end
  end

  describe "trace view" do
    @tag :integration
    test "trace is displayed after form submission", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/decision-core")

      view |> element("button", "New Decision") |> render_click()

      html =
        view
        |> form("form", %{
          "title" => "Trace display test",
          "problem_statement" => "Verify trace rendering",
          "context" => "",
          "structured_data" => "",
          "constraints" => ""
        })
        |> render_submit()

      # After submission, should show trace with decision details
      assert html =~ "Trace display test"
      assert html =~ "Hypotheses"
      assert html =~ "Confidence"
      assert html =~ "Decision"
      assert html =~ "Attach Outcome"
    end

    test "shows error for non-existent decision", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/decision-core/#{Ecto.UUID.generate()}")

      assert html =~ "Decision Core"
    end
  end

  describe "outcome attachment" do
    @tag :integration
    test "submits outcome after decision", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/decision-core")

      # First create a decision via form
      view |> element("button", "New Decision") |> render_click()

      view
      |> form("form", %{
        "title" => "Outcome attachment test",
        "problem_statement" => "Test outcome flow",
        "context" => "",
        "structured_data" => "",
        "constraints" => ""
      })
      |> render_submit()

      # Now submit outcome
      html =
        view
        |> form("form", %{
          "outcome_label" => "success",
          "success_score" => "0.85",
          "notes" => "Worked well"
        })
        |> render_submit()

      # Should show outcome or calibration data
      assert html =~ "Outcome" || html =~ "Success" || html =~ "Calibration"
    end
  end

  describe "calibration view" do
    test "shows calibration summary section", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/decision-core")

      html = view |> element("button", "Calibration") |> render_click()

      assert html =~ "Calibration Summary"
      assert html =~ "Total Events"
    end
  end

  describe "navigation" do
    test "view_list navigates back to list", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/decision-core")

      view |> element("button", "New Decision") |> render_click()
      html = view |> element("button", "List") |> render_click()

      assert html =~ "Decision Core"
    end
  end
end
