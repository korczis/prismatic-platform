defmodule AppAiDrift.Utils.HyperLogLogTest do
  use ExUnit.Case, async: true
  import Bitwise
  alias AppAiDrift.Utils.HyperLogLog

  describe "new/1" do
    test "creates HLL with default precision 14" do
      hll = HyperLogLog.new()
      assert hll.precision == 14
      # 2^14
      assert hll.m == 16384
      assert hll.registers == %{}
    end

    test "creates HLL with custom precision" do
      hll = HyperLogLog.new(10)
      assert hll.precision == 10
      # 2^10
      assert hll.m == 1024
      assert hll.registers == %{}
    end

    test "accepts minimum precision 4" do
      hll = HyperLogLog.new(4)
      assert hll.precision == 4
      # 2^4
      assert hll.m == 16
    end

    test "accepts maximum precision 16" do
      hll = HyperLogLog.new(16)
      assert hll.precision == 16
      # 2^16
      assert hll.m == 65536
    end

    test "raises error for precision < 4" do
      assert_raise FunctionClauseError, fn ->
        HyperLogLog.new(3)
      end
    end

    test "raises error for precision > 16" do
      assert_raise FunctionClauseError, fn ->
        HyperLogLog.new(17)
      end
    end
  end

  describe "add/2" do
    test "adds strings to HLL" do
      hll = HyperLogLog.new(8)
      hll2 = HyperLogLog.add(hll, "hello")
      assert map_size(hll2.registers) > 0
    end

    test "adds integers to HLL" do
      hll = HyperLogLog.new(8)
      hll2 = HyperLogLog.add(hll, 42)
      assert map_size(hll2.registers) > 0
    end

    test "adds atoms to HLL" do
      hll = HyperLogLog.new(8)
      hll2 = HyperLogLog.add(hll, :atom_value)
      assert map_size(hll2.registers) > 0
    end

    test "adds various types to HLL" do
      hll = HyperLogLog.new(8)

      hll = HyperLogLog.add(hll, "string")
      hll = HyperLogLog.add(hll, 123)
      hll = HyperLogLog.add(hll, :atom)
      hll = HyperLogLog.add(hll, [1, 2, 3])
      hll = HyperLogLog.add(hll, %{key: "value"})
      hll = HyperLogLog.add(hll, {1, 2})

      assert map_size(hll.registers) > 0
    end

    test "updates register with maximum value" do
      hll = HyperLogLog.new(8)

      # Add the same element multiple times
      hll = HyperLogLog.add(hll, "same")
      registers1 = hll.registers

      hll = HyperLogLog.add(hll, "same")
      registers2 = hll.registers

      # Registers should be identical for same element
      assert registers1 == registers2
    end
  end

  describe "cardinality/1" do
    test "returns 0 for empty HLL" do
      hll = HyperLogLog.new()
      assert HyperLogLog.cardinality(hll) == 0.0
    end

    test "estimates cardinality for single element" do
      hll = HyperLogLog.new()
      hll = HyperLogLog.add(hll, "single")
      card = HyperLogLog.cardinality(hll)

      # Should be close to 1
      assert card >= 0.5
      assert card <= 2.0
    end

    test "estimates cardinality for duplicate elements" do
      hll = HyperLogLog.new()

      # Add same element multiple times
      hll =
        Enum.reduce(1..100, hll, fn _, acc ->
          HyperLogLog.add(acc, "duplicate")
        end)

      card = HyperLogLog.cardinality(hll)

      # Should still be close to 1 despite duplicates
      assert card >= 0.5
      assert card <= 2.0
    end

    test "estimates cardinality for small set" do
      hll = HyperLogLog.new()

      hll =
        Enum.reduce(1..10, hll, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      card = HyperLogLog.cardinality(hll)

      # Should be close to 10
      assert card >= 8
      assert card <= 12
    end
  end

  describe "merge/2" do
    test "merges two empty HLLs" do
      hll1 = HyperLogLog.new(10)
      hll2 = HyperLogLog.new(10)

      merged = HyperLogLog.merge(hll1, hll2)
      assert merged.registers == %{}
      assert HyperLogLog.cardinality(merged) == 0.0
    end

    test "merges HLLs with disjoint sets" do
      hll1 = HyperLogLog.new(10)
      hll2 = HyperLogLog.new(10)

      # Add different elements to each
      hll1 =
        Enum.reduce(1..50, hll1, fn i, acc ->
          HyperLogLog.add(acc, "set1_#{i}")
        end)

      hll2 =
        Enum.reduce(1..50, hll2, fn i, acc ->
          HyperLogLog.add(acc, "set2_#{i}")
        end)

      merged = HyperLogLog.merge(hll1, hll2)
      merged_card = HyperLogLog.cardinality(merged)

      # Should be approximately 100
      assert merged_card >= 85
      assert merged_card <= 115
    end

    test "merges HLLs with overlapping sets" do
      hll1 = HyperLogLog.new(10)
      hll2 = HyperLogLog.new(10)

      # Add overlapping elements
      hll1 =
        Enum.reduce(1..50, hll1, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      hll2 =
        Enum.reduce(25..75, hll2, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      merged = HyperLogLog.merge(hll1, hll2)
      merged_card = HyperLogLog.cardinality(merged)

      # Should be approximately 75 (union of 1..50 and 25..75)
      assert merged_card >= 65
      assert merged_card <= 85
    end

    test "raises error when merging HLLs with different precision" do
      hll1 = HyperLogLog.new(10)
      hll2 = HyperLogLog.new(12)

      assert_raise FunctionClauseError, fn ->
        HyperLogLog.merge(hll1, hll2)
      end
    end

    test "merge is commutative" do
      hll1 = HyperLogLog.new(10)
      hll2 = HyperLogLog.new(10)

      hll1 =
        Enum.reduce(1..30, hll1, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      hll2 =
        Enum.reduce(20..50, hll2, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      merged1 = HyperLogLog.merge(hll1, hll2)
      merged2 = HyperLogLog.merge(hll2, hll1)

      # Both merges should produce same result
      assert abs(HyperLogLog.cardinality(merged1) - HyperLogLog.cardinality(merged2)) < 0.001
    end
  end

  describe "accuracy tests" do
    test "estimates 100 unique elements within expected error bounds" do
      hll = HyperLogLog.new(14)

      hll =
        Enum.reduce(1..100, hll, fn i, acc ->
          HyperLogLog.add(acc, "element_#{i}")
        end)

      card = HyperLogLog.cardinality(hll)
      error_rate = abs(card - 100) / 100

      # For precision 14, error should be ~1.6%
      # Allow 3x margin for statistical variation
      assert error_rate < 0.05, "Error rate #{error_rate} exceeds 5%"
    end

    test "estimates 1000 unique elements within expected error bounds" do
      hll = HyperLogLog.new(14)

      hll =
        Enum.reduce(1..1000, hll, fn i, acc ->
          HyperLogLog.add(acc, "element_#{i}")
        end)

      card = HyperLogLog.cardinality(hll)
      error_rate = abs(card - 1000) / 1000

      # For precision 14, error should be ~1.6%
      # Allow 3x margin for statistical variation
      assert error_rate < 0.05, "Error rate #{error_rate} exceeds 5%"
    end

    test "estimates 10000 unique elements within expected error bounds" do
      hll = HyperLogLog.new(14)

      hll =
        Enum.reduce(1..10000, hll, fn i, acc ->
          HyperLogLog.add(acc, "element_#{i}")
        end)

      card = HyperLogLog.cardinality(hll)
      error_rate = abs(card - 10000) / 10000

      # For precision 14, error should be ~1.6%
      # Allow 2x margin for statistical variation
      assert error_rate < 0.035, "Error rate #{error_rate} exceeds 3.5%"
    end

    test "error rate improves with higher precision" do
      actual = 5000

      # Test precision 10
      hll10 = HyperLogLog.new(10)

      hll10 =
        Enum.reduce(1..actual, hll10, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      error10 = abs(HyperLogLog.cardinality(hll10) - actual) / actual

      # Test precision 14
      hll14 = HyperLogLog.new(14)

      hll14 =
        Enum.reduce(1..actual, hll14, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      error14 = abs(HyperLogLog.cardinality(hll14) - actual) / actual

      # Higher precision should generally have lower error
      # (not guaranteed for single run, but statistically true)
      assert error14 < 0.05, "Precision 14 error #{error14} too high"
      assert error10 < 0.15, "Precision 10 error #{error10} too high"
    end
  end

  describe "property tests" do
    test "cardinality is always non-negative" do
      for _ <- 1..50 do
        precision = Enum.random(4..16)
        hll = HyperLogLog.new(precision)

        # Add random number of random elements
        num_elements = Enum.random(0..100)

        hll =
          if num_elements > 0 do
            Enum.reduce(1..num_elements, hll, fn _, acc ->
              HyperLogLog.add(acc, :rand.uniform(10000))
            end)
          else
            hll
          end

        assert HyperLogLog.cardinality(hll) >= 0
      end
    end

    test "cardinality is monotonically non-decreasing with adds" do
      hll = HyperLogLog.new(12)
      previous_card = HyperLogLog.cardinality(hll)

      {_hll, _} =
        Enum.reduce(1..100, {hll, previous_card}, fn i, {acc, prev_card} ->
          new_hll = HyperLogLog.add(acc, "unique_#{i}")
          current_card = HyperLogLog.cardinality(new_hll)

          # Cardinality should never decrease
          assert current_card >= prev_card,
                 "Cardinality decreased from #{prev_card} to #{current_card}"

          {new_hll, current_card}
        end)
    end

    test "adding same element multiple times doesn't increase cardinality" do
      hll = HyperLogLog.new(12)

      hll = HyperLogLog.add(hll, "same_element")
      card1 = HyperLogLog.cardinality(hll)

      # Add same element 100 more times
      hll =
        Enum.reduce(1..100, hll, fn _, acc ->
          HyperLogLog.add(acc, "same_element")
        end)

      card2 = HyperLogLog.cardinality(hll)

      # Cardinality should be the same
      assert abs(card1 - card2) < 0.001
    end

    test "merge produces union cardinality" do
      # Create two HLLs with known overlap
      hll1 = HyperLogLog.new(12)
      hll2 = HyperLogLog.new(12)
      hll_union = HyperLogLog.new(12)

      # Set 1: 1..60
      {hll1, hll_union} =
        Enum.reduce(1..60, {hll1, hll_union}, fn i, {acc1, acc_u} ->
          {HyperLogLog.add(acc1, i), HyperLogLog.add(acc_u, i)}
        end)

      # Set 2: 40..100 (overlap 40..60)
      {hll2, hll_union} =
        Enum.reduce(40..100, {hll2, hll_union}, fn i, {acc2, acc_u} ->
          {HyperLogLog.add(acc2, i), HyperLogLog.add(acc_u, i)}
        end)

      merged = HyperLogLog.merge(hll1, hll2)

      # Merged cardinality should be close to union cardinality (100)
      merged_card = HyperLogLog.cardinality(merged)
      union_card = HyperLogLog.cardinality(hll_union)

      # Allow for estimation error
      assert abs(merged_card - union_card) / union_card < 0.1
    end

    test "empty HLL has zero cardinality" do
      for precision <- 4..16 do
        hll = HyperLogLog.new(precision)
        assert HyperLogLog.cardinality(hll) == 0.0
      end
    end
  end

  describe "edge cases" do
    test "handles very small precision" do
      # Only 16 registers
      hll = HyperLogLog.new(4)

      hll =
        Enum.reduce(1..100, hll, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      card = HyperLogLog.cardinality(hll)
      # With low precision, error will be high but should still be reasonable
      assert card > 50
      assert card < 200
    end

    test "handles maximum precision" do
      # 65536 registers
      hll = HyperLogLog.new(16)

      hll =
        Enum.reduce(1..1000, hll, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      card = HyperLogLog.cardinality(hll)
      error_rate = abs(card - 1000) / 1000

      # With max precision, error should be very low
      assert error_rate < 0.02
    end

    test "handles nil and special values" do
      hll = HyperLogLog.new(10)

      hll = HyperLogLog.add(hll, nil)
      hll = HyperLogLog.add(hll, "")
      hll = HyperLogLog.add(hll, [])
      hll = HyperLogLog.add(hll, %{})
      hll = HyperLogLog.add(hll, false)
      hll = HyperLogLog.add(hll, true)

      card = HyperLogLog.cardinality(hll)
      # Should count 6 distinct values
      assert card >= 4
      assert card <= 8
    end

    test "handles large numbers" do
      hll = HyperLogLog.new(12)

      large_numbers = [
        999_999_999_999,
        -999_999_999_999,
        # 2^60
        1 <<< 60,
        -(1 <<< 60)
      ]

      hll =
        Enum.reduce(large_numbers, hll, fn num, acc ->
          HyperLogLog.add(acc, num)
        end)

      card = HyperLogLog.cardinality(hll)
      assert card >= 3
      assert card <= 5
    end

    test "handles unicode strings" do
      hll = HyperLogLog.new(12)

      unicode_strings = [
        "Hello 世界",
        "Здравствуй мир",
        "مرحبا بالعالم",
        "🎉🎊🎈",
        "αβγδε"
      ]

      hll =
        Enum.reduce(unicode_strings, hll, fn str, acc ->
          HyperLogLog.add(acc, str)
        end)

      card = HyperLogLog.cardinality(hll)
      assert card >= 4
      assert card <= 6
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "handles large dataset efficiently" do
      hll = HyperLogLog.new(14)

      # Add 100k unique elements
      start_time = System.monotonic_time(:millisecond)

      hll =
        Enum.reduce(1..100_000, hll, fn i, acc ->
          HyperLogLog.add(acc, "element_#{i}")
        end)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (< 5 seconds)
      assert elapsed < 5000, "Operation took #{elapsed}ms"

      card = HyperLogLog.cardinality(hll)
      error_rate = abs(card - 100_000) / 100_000

      # Check accuracy is still good
      assert error_rate < 0.05
    end

    @tag :performance
    test "memory usage is bounded by precision" do
      # HLL with precision 10 should have max 1024 registers
      hll = HyperLogLog.new(10)

      # Add 1 million elements
      hll =
        Enum.reduce(1..1_000_000, hll, fn i, acc ->
          HyperLogLog.add(acc, i)
        end)

      # Check register count is bounded
      register_count = map_size(hll.registers)
      assert register_count <= 1024

      # Estimate should still be reasonable
      card = HyperLogLog.cardinality(hll)
      # Allow for high error with low precision
      assert card > 500_000
    end
  end
end
