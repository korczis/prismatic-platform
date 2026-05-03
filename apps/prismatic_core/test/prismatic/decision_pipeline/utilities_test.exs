defmodule Prismatic.DecisionPipeline.UtilitiesTest do
  use ExUnit.Case, async: true
  doctest Prismatic.DecisionPipeline.Utilities

  alias Prismatic.DecisionPipeline.Utilities

  describe "clamp01/2" do
    test "passes through values in range" do
      assert Utilities.clamp01(0.0) == 0.0
      assert Utilities.clamp01(0.5) == 0.5
      assert Utilities.clamp01(1.0) == 1.0
    end

    test "clamps below zero to 0.0" do
      assert Utilities.clamp01(-0.5) == 0.0
      assert Utilities.clamp01(-100) == 0.0
    end

    test "clamps above one to 1.0" do
      assert Utilities.clamp01(1.5) == 1.0
      assert Utilities.clamp01(100) == 1.0
    end

    test "casts integers to floats" do
      assert Utilities.clamp01(0) === 0.0
      assert Utilities.clamp01(1) === 1.0
    end

    test "non-numeric input returns default 0.5" do
      assert Utilities.clamp01("not a number") == 0.5
      assert Utilities.clamp01(nil) == 0.5
      assert Utilities.clamp01(:foo) == 0.5
    end

    test "non-numeric input with explicit default" do
      assert Utilities.clamp01("not a number", 0.0) == 0.0
      assert Utilities.clamp01(nil, 1.0) == 1.0
    end
  end

  describe "percent/1" do
    test "rounds to integer percentage" do
      assert Utilities.percent(0.0) == 0
      assert Utilities.percent(0.5) == 50
      assert Utilities.percent(0.876) == 88
      assert Utilities.percent(1.0) == 100
    end

    test "clamps out-of-range values" do
      assert Utilities.percent(-0.5) == 0
      assert Utilities.percent(1.5) == 100
    end
  end

  describe "risk_level_for/1" do
    test "maps confidence bands to strings" do
      assert Utilities.risk_level_for(0.9) == "low"
      assert Utilities.risk_level_for(0.75) == "low"
      assert Utilities.risk_level_for(0.6) == "medium"
      assert Utilities.risk_level_for(0.5) == "medium"
      assert Utilities.risk_level_for(0.3) == "high"
      assert Utilities.risk_level_for(0.25) == "high"
      assert Utilities.risk_level_for(0.1) == "critical"
      assert Utilities.risk_level_for(0.0) == "critical"
    end

    test "non-numeric input falls to critical" do
      assert Utilities.risk_level_for(nil) == "critical"
      assert Utilities.risk_level_for("bad") == "critical"
    end
  end

  describe "risk_level_atom_for/1" do
    test "maps confidence bands to atoms" do
      assert Utilities.risk_level_atom_for(0.9) == :low
      assert Utilities.risk_level_atom_for(0.6) == :medium
      assert Utilities.risk_level_atom_for(0.3) == :high
      assert Utilities.risk_level_atom_for(0.0) == :critical
    end

    test "atom mirror of risk_level_for/1" do
      for c <- [0.0, 0.1, 0.25, 0.4, 0.5, 0.6, 0.75, 0.9, 1.0] do
        assert Atom.to_string(Utilities.risk_level_atom_for(c)) == Utilities.risk_level_for(c)
      end
    end
  end

  describe "confidence_label_to_strength/1" do
    test "maps :high/:medium/:low to canonical strengths" do
      assert Utilities.confidence_label_to_strength(:high) == 0.9
      assert Utilities.confidence_label_to_strength(:medium) == 0.6
      assert Utilities.confidence_label_to_strength(:low) == 0.4
    end

    test "passes through numeric inputs (clamped)" do
      assert Utilities.confidence_label_to_strength(0.85) == 0.85
      assert Utilities.confidence_label_to_strength(1.5) == 1.0
      assert Utilities.confidence_label_to_strength(-0.5) == 0.0
    end

    test "unknown atoms fall back to 0.5" do
      assert Utilities.confidence_label_to_strength(:unknown) == 0.5
      assert Utilities.confidence_label_to_strength(nil) == 0.5
    end
  end
end
