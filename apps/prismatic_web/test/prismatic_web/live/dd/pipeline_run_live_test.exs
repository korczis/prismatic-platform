defmodule PrismaticWeb.DD.PipelineRunLiveTest do
  @moduledoc """
  End-to-end LiveView tests for the DD pipeline run UI.

  Verifies that:
    * the page renders with the DD form
    * submitting a subject triggers `Prismatic.DueDiligence.run/1`
      via async, and the structured report is rendered
    * empty subject is rejected client-side without invoking the pipeline
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 180_000

  describe "GET /hub/dd/pipeline-run" do
    test "renders the DD pipeline form", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dd/pipeline-run")

      assert html =~ "Due Diligence Pipeline"
      assert html =~ "Subject"
      assert html =~ "Run due diligence"
    end
  end

  describe "submitting the form" do
    test "renders structured report after pipeline completes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd/pipeline-run")

      view
      |> form("#dd-pipeline-form", dd: %{subject: "Acme s.r.o."})
      |> render_submit()

      # async runs synchronously in test mode via render_async
      html = render_async(view, 5_000)

      assert html =~ "data-test=\"dd-result\""
      assert html =~ "Acme s.r.o."
      assert html =~ "Risk:"
      assert html =~ "Confidence:"
      assert html =~ "Signals"
      assert html =~ "Sources"
    end

    test "rejects empty subject without invoking pipeline", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd/pipeline-run")

      html =
        view
        |> form("#dd-pipeline-form", dd: %{subject: ""})
        |> render_submit()

      assert html =~ "data-test=\"dd-error\"" or html =~ "Subject is required"
      refute html =~ "data-test=\"dd-result\""
    end

    test "reset clears prior result", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/dd/pipeline-run")

      view
      |> form("#dd-pipeline-form", dd: %{subject: "Acme s.r.o."})
      |> render_submit()

      _ = render_async(view, 5_000)

      html =
        view
        |> element("button", "Reset")
        |> render_click()

      refute html =~ "data-test=\"dd-result\""
    end
  end
end
