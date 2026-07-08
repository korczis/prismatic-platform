defmodule PrismaticDd.RE.ReportTest do
  @moduledoc """
  Pure tests for the Phase 11 Report Generation layer.

  No repo, no network, no clock. The inputs are realistic Zelenec Base-case
  engine outputs assembled by hand from the real result structs
  (`AuditResult`, `PriceProfile`-shaped maps, `ZoneMetrics`, `Scenario`,
  `SourceProfile`-shaped maps). Every asserted number is present in the inputs —
  the report engine only formats and positions, it never computes a new figure.

  One test `IO.puts` the full rendered Markdown board pack so the deliverable a
  board reads is visible in the test run.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Absorption.Scenario
  alias PrismaticDd.RE.Audit.AuditResult
  alias PrismaticDd.RE.Competition.ZoneMetrics
  alias PrismaticDd.RE.Report

  # --- Zelenec Base-case fixtures (real result shapes) -----------------------

  # Headline: BP Base apartment price 140 000 CZK/m², :supported, sitting inside
  # the achievable band 138 100–148 800 against an asking consensus of 153 400
  # over n=35. These mirror what PrismaticDd.RE.Audit.audit_assumption/3 emits.
  defp base_audit do
    %AuditResult{
      status: :supported,
      evidence_score: 0.88,
      contradiction_score: 0.0,
      confidence_score: 0.84,
      risk_score: 0.0,
      uncertainty_score: 0.18,
      approval_impact_score: 0.9,
      achievable_band: {138_100.0, 148_800.0},
      rationale:
        "Asking consensus 153400.00 (n=35, weighted reliability 0.91); achievable " <>
          "band [138100.00, 148800.00] via 90–97% realization. BP value 140000.00 " <>
          "lies inside the achievable band with adequate evidence ⇒ :supported.",
      evidence_summary: %{
        sample_size: 35,
        asking_consensus: 153_400.0,
        achievable_low: 138_100.0,
        achievable_high: 148_800.0,
        weighted_reliability: 0.91,
        mean_reliability: 0.89,
        price_dispersion: 0.11,
        value: 140_000.0
      }
    }
  end

  # A second, lower-impact assumption (velocity) that fails closed — exercises the
  # fail-closed default path representation in the matrix.
  defp velocity_audit do
    %AuditResult{
      status: :unsupported,
      evidence_score: 0.0,
      contradiction_score: 0.0,
      confidence_score: 0.0,
      risk_score: 0.0,
      uncertainty_score: 0.9,
      approval_impact_score: 0.75,
      achievable_band: nil,
      rationale:
        "Category :velocity has no wired market-evidence path yet. Fail-closed: " <>
          "status :unsupported, evidence 0.0, uncertainty 0.9.",
      evidence_summary: %{sample_size: 0, category: :velocity, reason: :category_not_wired}
    }
  end

  # Price intelligence: asking corridor with median 153 400 and a *derived*
  # achievable series, plus a zone_achievable result and defensibility 0.92.
  defp price_intel do
    %{
      value: 140_000.0,
      defensibility: 0.92,
      profile: %{
        dimension: :project_zone,
        total_sample_size: 35,
        by_kind: %{
          asking: %{
            price_kind: :asking,
            sample_size: 35,
            price_corridor: {146_900.0, 153_400.0, 161_200.0},
            confidence_interval: {149_800.0, 157_000.0},
            median: 153_400.0,
            mean_reliability: 0.89,
            dispersion: 0.11,
            coverage_confidence: 1.0,
            derived: false
          },
          achievable: %{
            price_kind: :achievable,
            sample_size: 35,
            price_corridor: {132_210.0, 143_429.5, 156_364.0},
            confidence_interval: {134_820.0, 152_290.0},
            median: 143_429.5,
            mean_reliability: 0.89,
            dispersion: 0.11,
            coverage_confidence: 1.0,
            derived: true
          }
        },
        meta: %{}
      },
      zone_achievable: %{
        primary_zone_radius_m: 2000,
        asking_median: 153_400.0,
        achievable_band: {138_060.0, 148_798.0},
        coverage_confidence: 0.81,
        fallback_used?: false,
        sample_size: 28
      }
    }
  end

  defp competition_zones do
    [
      %ZoneMetrics{
        radius_m: 1000,
        area_km2: 3.14,
        sample_size: 3,
        competition_density_index: 0.09,
        supply_saturation_index: 0.04,
        developer_concentration_index: 0.7,
        future_supply_risk_index: 0.0,
        market_pressure_index: 0.12,
        coverage_confidence: 0.0
      },
      %ZoneMetrics{
        radius_m: 5000,
        area_km2: 78.5,
        sample_size: 35,
        competition_density_index: 0.41,
        supply_saturation_index: 0.33,
        developer_concentration_index: 0.22,
        future_supply_risk_index: 0.18,
        market_pressure_index: 0.46,
        coverage_confidence: 1.0
      }
    ]
  end

  # Six-scenario absorption table off a base of 8 units/month, 240 total units.
  defp absorption_scenarios do
    %{
      bull: scenario(:bull, 1.3, 10.4, 23.08, 23.08, 0.86, false),
      base: scenario(:base, 1.0, 8.0, 30.0, 30.0, 0.66, false),
      recovery: scenario(:recovery, 0.9, 7.2, 33.33, 33.33, 0.55, false),
      bear: scenario(:bear, 0.7, 5.6, 42.86, 42.86, 0.22, false),
      stress: scenario(:stress, 0.5, 4.0, 60.0, 60.0, 0.16, false),
      crisis: scenario(:crisis, 0.3, 2.4, 100.0, 100.0, 0.1, false)
    }
  end

  defp scenario(name, mult, monthly, moi, sellout, liquidity, floored?) do
    %Scenario{
      scenario: name,
      multiplier: mult,
      monthly_absorption: monthly,
      quarterly_absorption: monthly * 3,
      annual_absorption: monthly * 12,
      months_of_inventory: moi,
      sellout_months: sellout,
      liquidity_score: liquidity,
      rate_floored?: floored?
    }
  end

  defp source_profiles do
    [
      %{
        source_id: "sreality",
        reliability: 0.9,
        freshness: 0.95,
        coverage: 0.8,
        independence: 0.6,
        bias: 0.2,
        resolution: 0.7,
        consistency: 0.85
      }
    ]
  end

  defp board_challenges do
    [
      %{
        persona: "Skeptical CFO",
        blocker: "Asking prices ≠ realized; is 140k actually achievable?",
        severity: :high,
        response:
          "Achievable band 138.1k–148.8k derived via 90–97% realization; 140k sits inside."
      }
    ]
  end

  defp full_inputs do
    %{
      project: %{name: "Nový Zeleneč", scenario: "Base", segment: "byty", total_units: 240},
      audit_results: [
        {"Apartment price", :base, base_audit()},
        {"Sales velocity", :base, velocity_audit()}
      ],
      price_intel: price_intel(),
      competition_zones: competition_zones(),
      absorption_scenarios: absorption_scenarios(),
      board_challenges: board_challenges(),
      source_profiles: source_profiles()
    }
  end

  # --- Tests -----------------------------------------------------------------

  test "renders the full Zelenec Base board pack (visible in test output)" do
    %{markdown: md, structured: structured} = Report.board_pack(full_inputs())

    IO.puts("\n\n===== ZELENEC BASE — BOARD PACK (rendered Markdown) =====\n")
    IO.puts(md)
    IO.puts("\n===== executive_summary/1 =====\n")
    IO.puts(Report.executive_summary(full_inputs()))
    IO.puts("\n===== end =====\n")

    # Headline verdict + value present
    assert md =~ "SUPPORTED"
    assert md =~ "140"

    # Achievable band numbers present (grouped thousands)
    assert md =~ "138 100"
    assert md =~ "148 800"

    # Asking consensus present
    assert md =~ "153"

    # Asking vs achievable distinction is explicit and never collapsed
    assert md =~ "Asking"
    assert md =~ "Achievable"

    # Defensibility surfaced
    assert md =~ "0.92"

    # Structured mirror present
    assert structured.executive_verdict.status == :supported
  end

  test "missing absorption input fails closed (no crash, explicit marker)" do
    inputs = Map.delete(full_inputs(), :absorption_scenarios)

    %{markdown: md, structured: structured} = Report.board_pack(inputs)

    # Other sections still render
    assert md =~ "SUPPORTED"
    # Absorption section explicitly fails closed
    assert md =~ "INSUFFICIENT DATA"
    assert structured.absorption.status == :insufficient_data
  end

  test "structured map carries all eight sections" do
    %{structured: s} = Report.board_pack(full_inputs())

    for key <- [
          :executive_verdict,
          :assumption_matrix,
          :price_intelligence,
          :competition_topology,
          :absorption,
          :board_challenge_matrix,
          :evidence_sources,
          :caveats
        ] do
      assert Map.has_key?(s, key), "missing structured section #{inspect(key)}"
    end
  end

  test "assumption matrix lists every assumption" do
    %{structured: s} = Report.board_pack(full_inputs())

    assert length(s.assumption_matrix.rows) == 2
    labels = Enum.map(s.assumption_matrix.rows, & &1.label)
    assert "Apartment price" in labels
    assert "Sales velocity" in labels
  end

  test "competition topology flags the low-coverage zone" do
    %{markdown: md, structured: s} = Report.board_pack(full_inputs())

    assert s.competition_topology.low_coverage_zones != []
    assert md =~ "Low-coverage zones"
  end

  test "deterministic — identical inputs produce byte-identical packs" do
    a = Report.board_pack(full_inputs())
    b = Report.board_pack(full_inputs())

    assert a.markdown == b.markdown
    assert a.structured == b.structured
  end

  test "executive_summary is ≤200 words and leads with the verdict" do
    summary = Report.executive_summary(full_inputs())

    assert summary =~ "SUPPORTED"
    assert summary =~ "140"
    assert summary =~ "Asking"
    assert summary =~ "Achievable"

    word_count = summary |> String.split(~r/\s+/, trim: true) |> length()
    assert word_count <= 200, "executive_summary too long: #{word_count} words"
  end

  test "no audit results fails the verdict closed without crashing" do
    inputs = Map.put(full_inputs(), :audit_results, [])

    %{markdown: md, structured: s} = Report.board_pack(inputs)

    assert md =~ "INSUFFICIENT DATA"
    assert s.executive_verdict.status == :insufficient_data
    assert Report.executive_summary(inputs) =~ "INSUFFICIENT DATA"
  end
end
