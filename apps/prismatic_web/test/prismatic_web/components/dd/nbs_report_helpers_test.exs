defmodule PrismaticWeb.Components.DD.NbsReport.HelpersTest do
  @moduledoc """
  Exhaustive boundary tests for NBS Report Helpers styling functions.

  Tests every score boundary (0, 30, 31, 55, 56, 70, 71, 100),
  every verdict variant, and every hypothesis state.
  """

  use ExUnit.Case, async: true

  import PrismaticWeb.Components.DD.NbsReport.Helpers

  doctest PrismaticWeb.Components.DD.NbsReport.Helpers

  # ---------------------------------------------------------------------------
  # score_color_class boundary tests
  # ---------------------------------------------------------------------------

  describe "score_color_class/1 boundaries" do
    test "score 0 is green" do
      assert score_color_class(0) == "text-green-400"
    end

    test "score 30 is green (boundary)" do
      assert score_color_class(30) == "text-green-400"
    end

    test "score 31 is yellow (just past green)" do
      assert score_color_class(31) == "text-yellow-400"
    end

    test "score 55 is yellow (boundary)" do
      assert score_color_class(55) == "text-yellow-400"
    end

    test "score 56 is orange (just past yellow)" do
      assert score_color_class(56) == "text-orange-400"
    end

    test "score 70 is orange (boundary)" do
      assert score_color_class(70) == "text-orange-400"
    end

    test "score 71 is red (just past orange)" do
      assert score_color_class(71) == "text-red-400"
    end

    test "score 100 is red" do
      assert score_color_class(100) == "text-red-400"
    end
  end

  # ---------------------------------------------------------------------------
  # score_bar_class boundary tests
  # ---------------------------------------------------------------------------

  describe "score_bar_class/1 boundaries" do
    test "boundaries match color class boundaries" do
      assert score_bar_class(0) == "bg-green-500"
      assert score_bar_class(30) == "bg-green-500"
      assert score_bar_class(31) == "bg-yellow-500"
      assert score_bar_class(55) == "bg-yellow-500"
      assert score_bar_class(56) == "bg-orange-500"
      assert score_bar_class(70) == "bg-orange-500"
      assert score_bar_class(71) == "bg-red-500"
      assert score_bar_class(100) == "bg-red-500"
    end
  end

  # ---------------------------------------------------------------------------
  # verdict_config exhaustive
  # ---------------------------------------------------------------------------

  describe "verdict_config/1 exhaustive" do
    test "proceed has green styling" do
      c = verdict_config(:proceed)
      assert c.label == "PROCEED"
      assert c.border == "border-green-600"
      assert c.bg == "bg-green-950/30"
      assert c.text == "text-green-400"
    end

    test "proceed_with_conditions has yellow styling" do
      c = verdict_config(:proceed_with_conditions)
      assert c.label == "PROCEED WITH CONDITIONS"
      assert c.border == "border-yellow-600"
      assert c.bg == "bg-yellow-950/30"
      assert c.text == "text-yellow-400"
    end

    test "caution has orange styling" do
      c = verdict_config(:caution)
      assert c.label == "CAUTION"
      assert c.border == "border-orange-600"
      assert c.bg == "bg-orange-950/30"
      assert c.text == "text-orange-400"
    end

    test "halt has red styling" do
      c = verdict_config(:halt)
      assert c.label == "HALT"
      assert c.border == "border-red-600"
      assert c.bg == "bg-red-950/30"
      assert c.text == "text-red-500"
    end

    test "unknown falls back to caution" do
      assert verdict_config(:unknown) == verdict_config(:caution)
      assert verdict_config(nil) == verdict_config(:caution)
    end
  end

  # ---------------------------------------------------------------------------
  # default_tagline exhaustive
  # ---------------------------------------------------------------------------

  describe "default_tagline/1 exhaustive" do
    test "all verdicts have unique taglines" do
      taglines =
        [:proceed, :proceed_with_conditions, :caution, :halt]
        |> Enum.map(&default_tagline/1)

      assert Enum.count(Enum.uniq(taglines)) == 4
    end

    test "unknown returns assessment incomplete" do
      assert default_tagline(:foo) == "ASSESSMENT INCOMPLETE"
    end
  end

  # ---------------------------------------------------------------------------
  # hypothesis styling exhaustive
  # ---------------------------------------------------------------------------

  describe "hypothesis_status_class/1 exhaustive" do
    test "all statuses produce non-empty classes" do
      for status <- [:selected, :active, :rejected, :superseded, :unknown] do
        result = hypothesis_status_class(status)
        assert is_binary(result)
        assert String.length(result) > 0
      end
    end

    test "rejected has line-through" do
      assert hypothesis_status_class(:rejected) =~ "line-through"
    end
  end

  describe "hypothesis_bar_class/1 exhaustive" do
    test "all categories produce bg- classes" do
      for cat <- [:risk, :opportunity, :integrity, :operational, :neutral, :unknown] do
        result = hypothesis_bar_class(cat)
        assert result =~ "bg-"
      end
    end

    test "risk is red, opportunity is green" do
      assert hypothesis_bar_class(:risk) == "bg-red-500"
      assert hypothesis_bar_class(:opportunity) == "bg-green-500"
    end
  end

  describe "hypothesis_badge_class/1 exhaustive" do
    test "all statuses produce non-empty classes" do
      for status <- [:selected, :active, :rejected, :superseded, :unknown] do
        result = hypothesis_badge_class(status)
        assert is_binary(result)
        assert String.length(result) > 0
      end
    end
  end

  # ---------------------------------------------------------------------------
  # subject_type_label exhaustive
  # ---------------------------------------------------------------------------

  describe "subject_type_label/1 exhaustive" do
    test "all known types have specific labels" do
      assert subject_type_label("company") =~ "Corporate"
      assert subject_type_label("person") =~ "Individual"
      assert subject_type_label("asset") =~ "Asset"
      assert subject_type_label("deal") =~ "Deal"
      assert subject_type_label("domain") =~ "Domain"
    end

    test "all labels end with Due Diligence" do
      for type <- ["company", "person", "asset", "deal", "domain", "custom"] do
        assert subject_type_label(type) =~ "Due Diligence"
      end
    end

    test "unknown type uses raw string" do
      assert subject_type_label("spaceship") == "spaceship Due Diligence"
    end
  end
end
