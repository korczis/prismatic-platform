defmodule Prismatic.CASCADE.PatternDBTest do
  use ExUnit.Case, async: true

  alias Prismatic.CASCADE.PatternDB

  describe "get_patterns/1" do
    test "returns patterns for valid domain" do
      patterns = PatternDB.get_patterns(:dialyzer)
      assert is_list(patterns)
      assert length(patterns) > 0
      assert Enum.all?(patterns, &(&1.domain == :dialyzer))
    end

    test "returns patterns for all 13 domains" do
      domains = [
        :dialyzer,
        :credo,
        :compilation,
        :datetime_precision,
        :guard_functions,
        :impl_coverage,
        :memory_safety,
        :performance,
        :regression_prevention,
        :timing_patterns,
        :todo_management,
        :typespec_coverage,
        :unsafe_map_access
      ]

      for domain <- domains do
        patterns = PatternDB.get_patterns(domain)
        assert is_list(patterns), "Expected list for domain #{domain}"
        assert Enum.all?(patterns, &(&1.domain == domain))
      end
    end

    test "raises for invalid domain" do
      assert_raise ArgumentError, fn ->
        PatternDB.get_patterns(:invalid_domain)
      end
    end
  end

  describe "get_all_patterns/0" do
    test "returns all patterns across domains" do
      patterns = PatternDB.get_all_patterns()
      assert is_list(patterns)
      assert length(patterns) >= 30
    end

    test "all patterns have required fields" do
      patterns = PatternDB.get_all_patterns()

      for pattern <- patterns do
        assert Map.has_key?(pattern, :id)
        assert Map.has_key?(pattern, :name)
        assert Map.has_key?(pattern, :domain)
        assert Map.has_key?(pattern, :description)
        assert Map.has_key?(pattern, :severity)
        assert Map.has_key?(pattern, :confidence)
        assert pattern.severity in [:critical, :high, :medium, :low]
        assert pattern.confidence >= 0.0 and pattern.confidence <= 1.0
      end
    end
  end

  describe "pattern_count/0" do
    test "returns total pattern count" do
      count = PatternDB.pattern_count()
      assert is_integer(count)
      assert count >= 30
    end
  end

  describe "patterns_per_domain/0" do
    test "returns count for each domain" do
      counts = PatternDB.patterns_per_domain()
      assert is_map(counts)
      assert map_size(counts) == 13

      for {_domain, count} <- counts do
        assert is_integer(count)
        assert count >= 1
      end
    end

    test "sum of domain counts equals total" do
      counts = PatternDB.patterns_per_domain()
      sum = Enum.reduce(counts, 0, fn {_, count}, acc -> acc + count end)
      assert sum == PatternDB.pattern_count()
    end
  end

  describe "domains/0" do
    test "returns all 13 domains" do
      domains = PatternDB.domains()
      assert length(domains) == 13
      assert :dialyzer in domains
      assert :credo in domains
      assert :memory_safety in domains
      assert :performance in domains
    end
  end

  describe "get_pattern/1" do
    test "returns pattern by ID" do
      pattern = PatternDB.get_pattern("D1-TYPE-MISMATCH")
      assert pattern != nil
      assert pattern.id == "D1-TYPE-MISMATCH"
      assert pattern.domain == :dialyzer
    end

    test "returns nil for unknown ID" do
      pattern = PatternDB.get_pattern("UNKNOWN-PATTERN")
      assert pattern == nil
    end
  end

  describe "scannable_patterns/0" do
    test "returns patterns with regex" do
      patterns = PatternDB.scannable_patterns()
      assert is_list(patterns)
      assert Enum.all?(patterns, &(&1.regex != nil))
    end
  end

  describe "fixable_patterns/0" do
    test "returns patterns with fix templates" do
      patterns = PatternDB.fixable_patterns()
      assert is_list(patterns)
      assert Enum.all?(patterns, &(&1.fix_template != nil))
    end
  end

  describe "high_confidence_patterns/0" do
    test "returns patterns with confidence >= 0.90" do
      patterns = PatternDB.high_confidence_patterns()
      assert is_list(patterns)
      assert Enum.all?(patterns, &(&1.confidence >= 0.90))
    end
  end

  describe "critical_patterns/0" do
    test "returns critical severity patterns" do
      patterns = PatternDB.critical_patterns()
      assert is_list(patterns)
      assert Enum.all?(patterns, &(&1.severity == :critical))
    end

    test "includes memory safety patterns" do
      patterns = PatternDB.critical_patterns()
      ids = Enum.map(patterns, & &1.id)
      assert "D7-STRING-TO-ATOM" in ids
    end
  end

  describe "pattern structure" do
    test "dialyzer patterns have correct structure" do
      patterns = PatternDB.get_patterns(:dialyzer)
      pattern = Enum.find(patterns, &(&1.id == "D1-TYPE-MISMATCH"))

      assert pattern.name == "Type Mismatch CASCADE"
      assert pattern.severity == :high
      assert pattern.regex != nil
      assert pattern.fix_template != nil
      assert pattern.confidence == 0.95
      assert length(pattern.examples) > 0
    end

    test "memory safety patterns are critical severity" do
      patterns = PatternDB.get_patterns(:memory_safety)

      for pattern <- patterns do
        assert pattern.severity == :critical,
               "Expected memory safety pattern #{pattern.id} to be critical"
      end
    end
  end
end
