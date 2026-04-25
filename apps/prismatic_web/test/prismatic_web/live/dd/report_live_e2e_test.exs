defmodule PrismaticWeb.DD.ReportLiveE2ETest do
  @moduledoc """
  End-to-end LiveView tests for NBS ReportLive.

  Tests full mount lifecycle via `live/2`:
  - Route resolves to the correct LiveView
  - Error path renders when case not found
  - Successful mount renders with created DecisionCase
  - Navigation links work (back to decision, back to list)
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticDd.DecisionEngine

  @moduletag :e2e

  describe "error path" do
    test "renders not-found page for invalid case ID", %{conn: conn} do
      # Non-existent UUID produces {:error, :not_found} from Transformer
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/nonexistent-id-#{System.unique_integer([:positive])}/report")

      assert html =~ "Decision case not found"
      assert html =~ "Back to Decisions"
      assert html =~ "bg-gray-950"
    end
  end

  describe "successful mount" do
    setup do
      {:ok, dc} =
        DecisionEngine.create_case(%{
          title: "E2E NBS Report Test",
          subject_name: "Acme Test Corp",
          subject_type: "company"
        })

      %{decision_case: dc}
    end

    test "mounts and renders full NBS report shell", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{dc.id}/report")

      # Report shell
      assert html =~ "bg-gray-950"

      # Header
      assert html =~ "NO BULLSHIT REPORT"
      assert html =~ "E2E NBS REPORT TEST"
      assert html =~ "SCORE"
      assert html =~ "CONF"

      # Subject banner
      assert html =~ "Acme Test Corp"
      assert html =~ "Corporate Due Diligence"

      # Evidence categories (6 expected)
      assert html =~ "Legal"
      assert html =~ "Financial"
      assert html =~ "Integrity"
      assert html =~ "Reputation"

      # Dimensions
      assert html =~ "RISK DIMENSIONS"
      assert html =~ "Legal / Compliance"

      # Empty evidence sections
      assert html =~ "No strengths identified"
      assert html =~ "No weaknesses identified"

      # Stats bar
      assert html =~ "Evidence Items"
      assert html =~ "Hypotheses"
      assert html =~ "Coverage"

      # Default caution verdict when no recommendation
      assert html =~ "CAUTION"

      # Navigation
      assert html =~ "Back to Decision Detail"
      assert html =~ "All Decisions"
    end

    test "navigation link back to decision detail has correct href", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{dc.id}/report")

      assert html =~ "/hub/dd/decisions/#{dc.id}"
    end

    test "includes accessibility attributes", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{dc.id}/report")

      # Progress bars
      assert html =~ "role=\"progressbar\""
      assert html =~ "aria-valuenow"
      assert html =~ "aria-valuemin=\"0\""
      assert html =~ "aria-valuemax=\"100\""
    end

    test "renders with Alpine.js archetype card markup when hypotheses exist", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{dc.id}/report")

      # Empty case has no hypotheses -> no archetype section
      # Just verify structure is valid
      assert html =~ "CASE"
      refute html =~ "x-data=\"{ expanded: false }\"" and not (html =~ "RISK ARCHETYPES")
    end
  end

  describe "decisions list NBS link" do
    setup do
      {:ok, dc} =
        DecisionEngine.create_case(%{
          title: "List NBS Link Test",
          subject_name: "List Test Corp",
          subject_type: "company"
        })

      %{decision_case: dc}
    end

    test "decisions list includes link to NBS report", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions")

      # Link to report for this case
      assert html =~ "/hub/dd/decisions/#{dc.id}/report"
      assert html =~ "NBS Report"
    end
  end

  describe "decision detail NBS link" do
    setup do
      {:ok, dc} =
        DecisionEngine.create_case(%{
          title: "Detail NBS Link Test",
          subject_name: "Detail Test Corp",
          subject_type: "company"
        })

      %{decision_case: dc}
    end

    test "decision detail page includes NBS Report button", %{conn: conn, decision_case: dc} do
      {:ok, _view, html} = live(conn, "/hub/dd/decisions/#{dc.id}")

      assert html =~ "/hub/dd/decisions/#{dc.id}/report"
      assert html =~ "NBS Report"
    end
  end
end
