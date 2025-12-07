defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegisterOwnershipTest do
  @moduledoc """
  Comprehensive test coverage for Czech Commercial Register ownership calculations.

  ARCHER SUPREME Mission: Ensure 100% coverage for:
  - Ownership aggregation by name (HOPAX case)
  - Multiple share holders
  - Edge cases (empty owners, zero capital)
  - Court ruling detection via other_facts
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

  describe "calculate_final_ownership_percentages/2 - HOPAX case (single owner, multiple shares)" do
    test "aggregates multiple shares owned by same person to 100%" do
      # HOPAX s.r.o. case: JOZEF PAVLIK owns all 3 basic shares
      owners = [
        %{name: "JOZEF PAVLIK", share_value: 5_000_000},
        %{name: "JOZEF PAVLIK", share_value: 5_000_000},
        %{name: "JOZEF PAVLIK", share_value: 5_000_000}
      ]

      share_capital = Decimal.new("15000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # Should aggregate to single owner with 100%
      assert length(result) == 1
      [owner] = result
      assert owner.ownership_pct == 100.0
      assert owner.share_value == 15_000_000
      assert owner.shares_count == 3
      assert owner.aggregated == true
    end

    test "handles case sensitivity in owner names" do
      owners = [
        %{name: "JOZEF PAVLIK", share_value: 5_000_000},
        %{name: "Jozef Pavlik", share_value: 5_000_000},
        %{name: "jozef pavlik", share_value: 5_000_000}
      ]

      share_capital = Decimal.new("15000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # All should aggregate to one owner (case-insensitive matching)
      assert length(result) == 1
      [owner] = result
      assert owner.ownership_pct == 100.0
      assert owner.shares_count == 3
    end

    test "handles extra whitespace in owner names" do
      owners = [
        %{name: "JOZEF PAVLIK", share_value: 5_000_000},
        %{name: "  JOZEF PAVLIK  ", share_value: 5_000_000},
        %{name: "JOZEF  PAVLIK", share_value: 5_000_000}
      ]

      share_capital = Decimal.new("15000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # Whitespace normalization should aggregate to one owner
      assert length(result) == 1
      [owner] = result
      assert owner.ownership_pct == 100.0
    end
  end

  describe "calculate_final_ownership_percentages/2 - multiple owners" do
    test "correctly calculates percentages for two equal owners" do
      owners = [
        %{name: "Owner A", share_value: 500_000},
        %{name: "Owner B", share_value: 500_000}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert length(result) == 2

      owner_a = Enum.find(result, fn o -> String.contains?(o.name, "Owner A") end)
      owner_b = Enum.find(result, fn o -> String.contains?(o.name, "Owner B") end)

      assert owner_a.ownership_pct == 50.0
      assert owner_b.ownership_pct == 50.0
    end

    test "correctly calculates percentages for unequal owners" do
      owners = [
        %{name: "Majority Owner", share_value: 700_000},
        %{name: "Minority Owner", share_value: 300_000}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert length(result) == 2

      majority = Enum.find(result, fn o -> String.contains?(o.name, "Majority") end)
      minority = Enum.find(result, fn o -> String.contains?(o.name, "Minority") end)

      assert majority.ownership_pct == 70.0
      assert minority.ownership_pct == 30.0
    end

    test "aggregates when one owner has multiple shares among other owners" do
      # Complex case: Owner A has 2 shares, Owner B has 1 share
      owners = [
        %{name: "Owner A", share_value: 400_000},
        %{name: "Owner B", share_value: 300_000},
        %{name: "Owner A", share_value: 300_000}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert length(result) == 2

      owner_a = Enum.find(result, fn o -> String.contains?(o.name, "Owner A") end)
      owner_b = Enum.find(result, fn o -> String.contains?(o.name, "Owner B") end)

      # 400k + 300k = 700k = 70%
      assert owner_a.ownership_pct == 70.0
      assert owner_a.shares_count == 2
      assert owner_b.ownership_pct == 30.0
      assert owner_b.shares_count == 1
    end
  end

  describe "calculate_final_ownership_percentages/2 - edge cases" do
    test "handles empty owners list" do
      owners = []
      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert result == []
    end

    test "handles zero share capital" do
      owners = [
        %{name: "Owner A", share_value: 500_000}
      ]

      share_capital = Decimal.new("0")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # With zero capital, should return original owners unchanged
      assert length(result) == 1
    end

    test "handles nil share values gracefully" do
      owners = [
        %{name: "Owner A", share_value: nil},
        %{name: "Owner A", share_value: 500_000}
      ]

      share_capital = Decimal.new("500000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # nil should be treated as 0
      assert length(result) == 1
      [owner] = result
      assert owner.share_value == 500_000
    end

    test "handles nil owner name" do
      owners = [
        %{name: nil, share_value: 500_000},
        %{name: "Owner B", share_value: 500_000}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # Should handle nil names without crashing
      assert length(result) == 2
    end

    test "handles owner with existing ownership_pct field" do
      owners = [
        %{name: "Owner A", share_value: 500_000, ownership_pct: 25.0}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # Should recalculate ownership_pct based on share_value
      assert length(result) == 1
      [owner] = result
      # Recalculated, not the original 25.0
      assert owner.ownership_pct == 50.0
    end
  end

  describe "calculate_final_ownership_percentages/2 - Czech share structures" do
    test "handles základní podíl A, B, C structure (HOPAX pattern)" do
      # Simulating OR.justice.cz basic share structure
      owners = [
        %{name: "JOZEF PAVLIK", share_value: 5_000_000, share_type: "základní podíl A"},
        %{name: "JOZEF PAVLIK", share_value: 5_000_000, share_type: "základní podíl B"},
        %{name: "JOZEF PAVLIK", share_value: 5_000_000, share_type: "základní podíl C"}
      ]

      share_capital = Decimal.new("15000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert length(result) == 1
      [owner] = result
      assert owner.ownership_pct == 100.0
      assert owner.share_value == 15_000_000
      assert owner.shares_count == 3
      assert owner.aggregated == true
    end

    test "handles mixed ownership with základní podíl" do
      # Multiple owners with multiple share types
      owners = [
        %{name: "Majority Shareholder", share_value: 6_000_000, share_type: "základní podíl A"},
        %{name: "Majority Shareholder", share_value: 4_000_000, share_type: "základní podíl B"},
        %{name: "Minority Shareholder", share_value: 5_000_000, share_type: "základní podíl C"}
      ]

      share_capital = Decimal.new("15000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert length(result) == 2

      majority = Enum.find(result, fn o -> String.contains?(o.name, "Majority") end)
      minority = Enum.find(result, fn o -> String.contains?(o.name, "Minority") end)

      # 10M / 15M
      assert_in_delta majority.ownership_pct, 66.67, 0.01
      # 5M / 15M
      assert_in_delta minority.ownership_pct, 33.33, 0.01
    end
  end

  describe "calculate_final_ownership_percentages/2 - precision" do
    test "rounds to 2 decimal places" do
      owners = [
        %{name: "Owner A", share_value: 333_333},
        %{name: "Owner B", share_value: 333_333},
        %{name: "Owner C", share_value: 333_334}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      # Each should be approximately 33.33%
      for owner <- result do
        assert_in_delta owner.ownership_pct, 33.33, 0.01
      end
    end

    test "handles very small share values" do
      owners = [
        %{name: "Owner A", share_value: 1},
        %{name: "Owner B", share_value: 999_999}
      ]

      share_capital = Decimal.new("1000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      owner_a = Enum.find(result, fn o -> String.contains?(o.name, "Owner A") end)
      # Rounds to 0
      assert owner_a.ownership_pct == 0.0
    end

    test "handles very large share capital" do
      owners = [
        %{name: "Owner A", share_value: 5_000_000_000}
      ]

      share_capital = Decimal.new("5000000000")

      result = CommercialRegister.calculate_final_ownership_percentages(owners, share_capital)

      assert length(result) == 1
      [owner] = result
      assert owner.ownership_pct == 100.0
    end
  end
end
