defmodule PrismaticWeb.DD.Cases.Helpers.BadgesTest do
  @moduledoc """
  Pure-function tests for `PrismaticWeb.DD.Cases.Helpers.Badges`.
  Locks down every CSS-class / icon / SVG-path return value so the
  next refactor wave (per-tab component extraction) cannot drift the
  visual contract by accident.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Cases.Helpers.Badges

  describe "tab_class/2" do
    test "active tab returns blue underline class" do
      out = Badges.tab_class(:overview, :overview)
      assert out =~ "border-blue-500"
      assert out =~ "text-blue-400"
    end

    test "inactive tab returns transparent border" do
      out = Badges.tab_class(:overview, :entities)
      assert out =~ "border-transparent"
      assert out =~ "text-gray-400"
    end
  end

  describe "case_status_badge/1" do
    test "all known status atoms map to distinct color families" do
      assert Badges.case_status_badge(:active) =~ "green"
      assert Badges.case_status_badge(:draft) =~ "gray"
      assert Badges.case_status_badge(:review) =~ "yellow"
      assert Badges.case_status_badge(:closed) =~ "blue"
    end

    test "unknown status falls through to gray" do
      assert Badges.case_status_badge(:bogus) =~ "gray"
    end
  end

  describe "case_risk_badge/1" do
    test "5 risk atoms map to distinct color families" do
      assert Badges.case_risk_badge(:low) =~ "green"
      assert Badges.case_risk_badge(:medium) =~ "yellow"
      assert Badges.case_risk_badge(:high) =~ "orange"
      assert Badges.case_risk_badge(:critical) =~ "indigo"
    end

    test "fallback for unknown risk" do
      assert Badges.case_risk_badge(:unknown) =~ "gray"
    end
  end

  describe "entity_risk_class/1 — string-typed risk levels" do
    test "uppercase risk strings map to colors" do
      assert Badges.entity_risk_class("LOW") =~ "green"
      assert Badges.entity_risk_class("MEDIUM") =~ "yellow"
      assert Badges.entity_risk_class("HIGH") =~ "orange"
      assert Badges.entity_risk_class("CRITICAL") =~ "indigo"
      assert Badges.entity_risk_class("NEGLIGIBLE") =~ "emerald"
      assert Badges.entity_risk_class("INFORMATIONAL") =~ "blue"
    end

    test "unknown risk string → gray" do
      assert Badges.entity_risk_class("UNKNOWN") =~ "gray"
    end
  end

  describe "investigation_status_class/1 + finding_risk_class/1" do
    test "investigation status strings" do
      assert Badges.investigation_status_class("completed") =~ "green"
      assert Badges.investigation_status_class("running") =~ "blue"
      assert Badges.investigation_status_class("failed") =~ "indigo"
      assert Badges.investigation_status_class("queued") =~ "gray"
    end

    test "finding risk strings" do
      assert Badges.finding_risk_class("critical") =~ "indigo"
      assert Badges.finding_risk_class("high") =~ "orange"
      assert Badges.finding_risk_class("medium") =~ "yellow"
      assert Badges.finding_risk_class("low") =~ "green"
      assert Badges.finding_risk_class("info") =~ "gray"
    end
  end

  describe "entity_icon/1 + entity_icon_class/1" do
    test "person → 👤 + purple bg" do
      assert Badges.entity_icon(:person) == "👤"
      assert Badges.entity_icon_class(:person) =~ "purple"
    end

    test "company → 🏢 + blue bg" do
      assert Badges.entity_icon(:company) == "🏢"
      assert Badges.entity_icon_class(:company) =~ "blue"
    end

    test "domain → 🌐 + green bg" do
      assert Badges.entity_icon(:domain) == "🌐"
      assert Badges.entity_icon_class(:domain) =~ "green"
    end

    test "asset → 💰 (no dedicated bg, falls through)" do
      assert Badges.entity_icon(:asset) == "💰"
      assert Badges.entity_icon_class(:asset) =~ "white"
    end

    test "unknown → 📄 + white fallback" do
      assert Badges.entity_icon(:other) == "📄"
      assert Badges.entity_icon_class(:other) =~ "white"
    end
  end

  describe "confidence_*/1 (5 tier scale: 90/70/50/30/<30)" do
    test "color follows the 90/70/50/30 thresholds" do
      assert Badges.confidence_color_class(95) == "text-emerald-400"
      assert Badges.confidence_color_class(75) == "text-blue-400"
      assert Badges.confidence_color_class(55) == "text-yellow-400"
      assert Badges.confidence_color_class(35) == "text-orange-400"
      assert Badges.confidence_color_class(10) == "text-indigo-400"
    end

    test "bar follows same thresholds with bg-* prefix" do
      assert Badges.confidence_bar_class(95) == "bg-emerald-500"
      assert Badges.confidence_bar_class(0) == "bg-indigo-500"
    end

    test "label follows same thresholds with English words" do
      assert Badges.confidence_label(95) == "Verified"
      assert Badges.confidence_label(75) == "Strong"
      assert Badges.confidence_label(55) == "Moderate"
      assert Badges.confidence_label(35) == "Limited"
      assert Badges.confidence_label(10) == "Uncertain"
    end
  end

  describe "footprint_*/1 (5 tier scale: 8/6/4/2/<2)" do
    test "labels for footprint score" do
      assert Badges.footprint_score_label(9) == "Excellent"
      assert Badges.footprint_score_label(6) == "Strong"
      assert Badges.footprint_score_label(4) == "Moderate"
      assert Badges.footprint_score_label(2) == "Minimal"
      assert Badges.footprint_score_label(1) == "Low"
    end

    test "badge_class follows same thresholds" do
      assert Badges.footprint_score_badge_class(9) =~ "emerald"
      assert Badges.footprint_score_badge_class(6) =~ "blue"
      assert Badges.footprint_score_badge_class(4) =~ "yellow"
      assert Badges.footprint_score_badge_class(2) =~ "orange"
      assert Badges.footprint_score_badge_class(0) =~ "indigo"
    end

    test "gauge_dasharray returns formatted SVG dash string" do
      out = Badges.footprint_gauge_dasharray(5, 10)
      assert is_binary(out)
      [filled, total] = String.split(out)
      assert {_, ""} = Float.parse(filled)
      assert {_, ""} = Float.parse(total)
    end

    test "gauge_dasharray clamps overrun to 100%" do
      [filled1, total1] = Badges.footprint_gauge_dasharray(15, 10) |> String.split()
      assert filled1 == total1
    end
  end

  describe "osint_source_class/1 + osint_source_dot/1" do
    test "github/gitlab classed as :code → emerald colors" do
      assert Badges.osint_source_class("github") =~ "emerald"
      assert Badges.osint_source_dot("gitlab") =~ "emerald"
    end

    test "twitter/keybase classed as :social → blue colors" do
      assert Badges.osint_source_class("twitter") =~ "blue"
      assert Badges.osint_source_dot("keybase") =~ "blue"
    end

    test "linkedin classed as :professional → indigo colors" do
      assert Badges.osint_source_class("linkedin") =~ "indigo"
    end

    test "unknown source falls through to gray/white" do
      assert Badges.osint_source_class("zzzz") =~ "white"
      assert Badges.osint_source_dot("zzzz") =~ "gray"
    end
  end

  describe "platform_category_dot_class/1 + platform_category_class/1" do
    test "5 categories + fallback" do
      for cat <- ~w(social professional code content communication) do
        assert is_binary(Badges.platform_category_dot_class(cat))
        assert is_binary(Badges.platform_category_class(cat))
      end

      assert Badges.platform_category_dot_class("zzz") =~ "gray"
      assert Badges.platform_category_class("zzz") =~ "gray"
    end
  end

  describe "identifier_icon_class/1 + identifier_icon_letter/1" do
    test "linkedin variants" do
      assert Badges.identifier_icon_class("linkedin") =~ "blue"
      assert Badges.identifier_icon_letter("linkedin_url") == "LI"
    end

    test "email" do
      assert Badges.identifier_icon_class("email") =~ "emerald"
      assert Badges.identifier_icon_letter("email_address") == "@"
    end

    test "fallback uses uppercase 2-char prefix" do
      assert Badges.identifier_icon_letter("custom_field") == "CU"
    end
  end

  describe "social_icon_class/1 + social_icon_letter/1" do
    test "github" do
      assert Badges.social_icon_class("github") =~ "gray"
      assert Badges.social_icon_letter("github") == "GH"
    end

    test "fallback uses uppercase 2-char prefix" do
      assert Badges.social_icon_letter("zzzzz") == "ZZ"
    end
  end

  describe "metadata_subject_*/1" do
    test "icon emoji per subject" do
      assert Badges.metadata_subject_icon("person") == "👤"
      assert Badges.metadata_subject_icon("company") == "🏢"
      assert Badges.metadata_subject_icon(:network) == "🕸️"
      assert Badges.metadata_subject_icon(:unknown) == "🔍"
    end

    test "bg color per subject" do
      assert Badges.metadata_subject_bg("person") =~ "purple"
      assert Badges.metadata_subject_bg("network") =~ "yellow"
    end

    test "label is capitalized type or 'General' for nil" do
      assert Badges.metadata_subject_label(nil) == "General"
      assert Badges.metadata_subject_label("person") == "Person"
    end
  end

  describe "metadata_investigation_depth_label/1" do
    test "4 tiers: 8+/5+/3+/<3" do
      assert Badges.metadata_investigation_depth_label(10) == "Deep"
      assert Badges.metadata_investigation_depth_label(5) == "Standard"
      assert Badges.metadata_investigation_depth_label(3) == "Surface"
      assert Badges.metadata_investigation_depth_label(0) == "Initial"
    end

    test "non-number returns Initial" do
      assert Badges.metadata_investigation_depth_label("garbage") == "Initial"
    end
  end

  describe "timeline_dot_class/1 + timeline_icon_path/1" do
    test "all 4 known event types map to dot color" do
      assert Badges.timeline_dot_class(:created) == "bg-green-500"
      assert Badges.timeline_dot_class(:entity_added) == "bg-blue-500"
      assert Badges.timeline_dot_class(:note) == "bg-yellow-500"
      assert Badges.timeline_dot_class(:status) == "bg-purple-500"
      assert Badges.timeline_dot_class(:other) == "bg-gray-500"
    end

    test "icon paths are non-empty SVG path strings" do
      for type <- [:created, :entity_added, :note, :status, :other] do
        path = Badges.timeline_icon_path(type)
        assert is_binary(path)
        assert path =~ ~r/^[Mm]/, "expected SVG path to start with M/m for #{inspect(type)}"
      end
    end
  end
end
