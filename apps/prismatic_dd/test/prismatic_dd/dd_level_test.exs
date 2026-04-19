defmodule PrismaticDd.DDLevelTest do
  use ExUnit.Case, async: true
  doctest PrismaticDd.DDLevel

  alias PrismaticDd.DDLevel

  describe "criteria/1" do
    test "L5 is cross-validated: 2 sources, 0.7 confidence, contradictions flagged" do
      c = DDLevel.criteria(5)
      assert c.min_sources == 2
      assert c.min_confidence == 0.7
      assert c.flag_contradictions == true
      assert :czech_registry in c.source_tiers
    end

    test "L0 is raw ingestion: any source, any confidence" do
      c = DDLevel.criteria(0)
      assert c.min_sources == 1
      assert c.min_confidence == 0.0
      assert c.flag_contradictions == false
    end

    test "L9 is adversarial forensic: 3 sources, 0.85 confidence" do
      c = DDLevel.criteria(9)
      assert c.min_sources == 3
      assert c.min_confidence == 0.85
      assert c.flag_contradictions == true
      assert :sanctions in c.source_tiers
      assert :eu_crossborder in c.source_tiers
    end

    test "returns nil for out-of-range level" do
      assert DDLevel.criteria(-1) == nil
      assert DDLevel.criteria(10) == nil
      assert DDLevel.criteria(:foo) == nil
    end
  end

  describe "definition/1" do
    test "L5 definition has name and description" do
      d = DDLevel.definition(5)
      assert d.level == 5
      assert d.name == "Cross-validated"
      assert String.contains?(d.description, "Decision-grade")
      assert is_map(d.criteria)
    end

    test "returns nil for invalid level" do
      assert DDLevel.definition(100) == nil
    end
  end

  describe "all/0" do
    test "returns 10 levels (0..9) in order" do
      all = DDLevel.all()
      assert length(all) == 10
      assert Enum.map(all, & &1.level) == Enum.to_list(0..9)
    end

    test "each level has required fields" do
      for d <- DDLevel.all() do
        assert is_integer(d.level)
        assert is_binary(d.name)
        assert is_binary(d.description)
        assert is_integer(d.criteria.min_sources)
        assert is_float(d.criteria.min_confidence)
        assert is_boolean(d.criteria.flag_contradictions)
        assert is_list(d.criteria.source_tiers)
      end
    end

    test "min_sources is monotonic non-decreasing" do
      mins = DDLevel.all() |> Enum.map(& &1.criteria.min_sources)
      assert mins == Enum.sort(mins)
    end

    test "min_confidence is monotonic non-decreasing" do
      confs = DDLevel.all() |> Enum.map(& &1.criteria.min_confidence)
      assert confs == Enum.sort(confs)
    end

    test "contradictions are flagged starting at L5" do
      for d <- DDLevel.all() do
        if d.level >= 5 do
          assert d.criteria.flag_contradictions == true, "L#{d.level} should flag contradictions"
        else
          assert d.criteria.flag_contradictions == false, "L#{d.level} should not flag contradictions"
        end
      end
    end
  end

  describe "valid?/1" do
    test "accepts 0..9" do
      for l <- 0..9, do: assert(DDLevel.valid?(l))
    end

    test "rejects out-of-range and non-integer" do
      refute DDLevel.valid?(-1)
      refute DDLevel.valid?(10)
      refute DDLevel.valid?(5.0)
      refute DDLevel.valid?("5")
      refute DDLevel.valid?(nil)
    end
  end
end
