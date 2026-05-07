defmodule PrismaticWeb.DD.Cases.Components.Overview.CaseInfoCardTest do
  @moduledoc """
  Render-only tests for the Phase 12 / M5M Task 2 component
  `Components.Overview.CaseInfoCard`. Locks the section header,
  the five `<dt>`/`<dd>` rows (status, risk, id, created, updated),
  and verifies that the helper-driven badge classes appear.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.CaseInfoCard

  defp case_data do
    now = ~U[2026-05-07 12:00:00Z]

    %{
      id: "ddcase_01HXYZ123",
      status: :active,
      risk_level: :high,
      created_at: now,
      updated_at: now
    }
  end

  describe "CaseInfoCard — section header" do
    test "renders the Case Information section header" do
      html = render_component(&CaseInfoCard.case_info_card/1, case_data: case_data())

      assert html =~ ~r/<h3[^>]*>\s*Case Information\s*<\/h3>/
    end
  end

  describe "CaseInfoCard — definition list rows" do
    test "renders the five definition list rows" do
      html = render_component(&CaseInfoCard.case_info_card/1, case_data: case_data())

      assert html =~ "Status"
      assert html =~ "Risk Level"
      assert html =~ "Case ID"
      assert html =~ "Created"
      assert html =~ "Last Updated"
    end

    test "renders the case_data.id verbatim" do
      html = render_component(&CaseInfoCard.case_info_card/1, case_data: case_data())

      assert html =~ "ddcase_01HXYZ123"
    end

    test "renders the risk-level badge with 'risk' suffix" do
      html = render_component(&CaseInfoCard.case_info_card/1, case_data: case_data())

      assert html =~ "risk"
    end
  end

  describe "CaseInfoCard — helper output" do
    test "applies a status-badge CSS class span on the status row" do
      html = render_component(&CaseInfoCard.case_info_card/1, case_data: case_data())

      # case_status_badge/1 returns a class string with at least one tailwind token
      assert html =~ ~r/<span class="[^"]*(green|emerald|amber|red|blue|gray)[^"]*">/
    end
  end
end
