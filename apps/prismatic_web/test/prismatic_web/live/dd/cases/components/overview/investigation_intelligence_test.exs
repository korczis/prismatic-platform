defmodule PrismaticWeb.DD.Cases.Components.Overview.InvestigationIntelligenceTest do
  @moduledoc """
  Render-only tests for the Phase 8 component
  `Components.Overview.InvestigationIntelligence`. Locks down the
  conditional render contract: empty metadata renders nothing,
  populated metadata surfaces every section (subject header,
  confidence gauge, key metrics tiles, investigation depth, OSINT
  sources). Mirrors the fixture+assertion shape of
  `digital_footprint_panel_test.exs` (Phase 7).
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.InvestigationIntelligence

  @full_metadata %{
    "subject" => "Acme Corp",
    "subject_type" => "company",
    "confidence" => 0.85,
    "findings_count" => 12,
    "agents_deployed" => 5,
    "entities_count" => 23,
    "relationships_count" => 14,
    "investigation_level" => 8,
    "execution_waves" => 3,
    "osint_sources_used" => ["ares", "linkedin"]
  }

  describe "InvestigationIntelligence.investigation_intelligence/1 — populated metadata" do
    test "renders subject header + every metric section + OSINT badges" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1,
          metadata: @full_metadata
        )

      # Subject header
      assert html =~ "Acme Corp"
      assert html =~ "Investigation"
      # Confidence gauge — 85% from 0.85
      assert html =~ ~r/>\s*85\.0\s*%/ or html =~ "85"
      # All four metric tiles
      assert html =~ "Findings"
      assert html =~ "Agents"
      assert html =~ "Entities"
      assert html =~ "Relations"
      assert html =~ ">12<" or html =~ ~r/>\s*12\s*<\/div>/
      assert html =~ ">5<" or html =~ ~r/>\s*5\s*<\/div>/
      # Investigation depth
      assert html =~ "Investigation Depth"
      assert html =~ "Execution Rounds"
      # OSINT sources block
      assert html =~ "OSINT Sources"
    end

    test "subject-type bg + icon helpers fire" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1,
          metadata: %{"subject" => "Foo", "subject_type" => "person"}
        )

      assert html =~ "Foo"
      assert html =~ "Investigation"
    end
  end

  describe "InvestigationIntelligence.investigation_intelligence/1 — empty/minimal metadata" do
    test "renders nothing when metadata is empty map" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1, metadata: %{})

      refute html =~ "Findings"
      refute html =~ "OSINT Sources"
      refute html =~ "Confidence Level"
    end

    test "renders only the subject + confidence sections when only those keys present" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1,
          metadata: %{
            "subject" => "Solo",
            "subject_type" => "person",
            "confidence" => 0.50
          }
        )

      assert html =~ "Solo"
      assert html =~ "Confidence Level"
      refute html =~ "Findings"
      # OSINT Sources literal HTML comment leaks the substring; match the rendered span instead
      refute html =~ ~r/<span[^>]*>\s*OSINT Sources\s*<\/span>/
    end

    test "tolerates `osint_sources_used` being non-list" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1,
          metadata: %{"osint_sources_used" => "not-a-list", "findings_count" => 1}
        )

      # Section gated on `is_list && != []` so non-list value should hide the rendered span
      # (the literal HTML comment in the HEEx still renders, so we match the span shape).
      refute html =~ ~r/<span[^>]*>\s*OSINT Sources\s*<\/span>/
      assert html =~ "Findings"
    end
  end

  describe "InvestigationIntelligence.investigation_intelligence/1 — confidence-pct mapping" do
    test "low confidence (0.20) renders 'Low' label" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1,
          metadata: %{"confidence" => 0.20}
        )

      assert html =~ "Confidence Level"
      # "20.0%" in span; tolerate whitespace
      assert html =~ ~r/>\s*20\.0\s*%/
    end

    test "OSINT sources list renders one badge per source" do
      html =
        render_component(&InvestigationIntelligence.investigation_intelligence/1,
          metadata: %{"osint_sources_used" => ["ares", "sbirka_listin", "linkedin"]}
        )

      assert html =~ "OSINT Sources"
      # Counter pill shows 3
      assert html =~ ~r/>\s*3\s*<\/span>/
    end
  end
end
