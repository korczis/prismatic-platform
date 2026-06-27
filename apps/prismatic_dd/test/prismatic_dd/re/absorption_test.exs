defmodule PrismaticDd.RE.AbsorptionTest do
  @moduledoc """
  Pure tests for the Phase 7 absorption engine. No repo.

  Covers months-of-inventory math, the strict bull→base→bear→stress→crisis
  ordering, the fail-closed zero-rate guard, BP fail-closed extraction, and
  determinism. Prints the six-scenario table for a Zeleneč-shaped example.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Absorption
  alias PrismaticDd.RE.Absorption.Scenario

  doctest PrismaticDd.RE.Absorption

  @delta 1.0e-2

  describe "absorb/2 — months-of-inventory math" do
    test "120 inventory, base 10/mo ⇒ 12 months base; bear (×0.7) ⇒ ~17.1 months" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})

      # base: 120 / (10 × 1.0) = 12.0
      assert_in_delta m.base.months_of_inventory, 12.0, @delta
      # bear: 120 / (10 × 0.7) = 120 / 7 = 17.142857...
      assert_in_delta m.bear.months_of_inventory, 17.143, @delta
    end

    test "monthly / quarterly / annual absorption are consistent" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})

      s = m.base
      assert_in_delta s.monthly_absorption, 10.0, @delta
      assert_in_delta s.quarterly_absorption, 30.0, @delta
      assert_in_delta s.annual_absorption, 120.0, @delta
    end

    test "sellout_months uses total_units; defaults to months_of_inventory when absent" do
      {:ok, with_total} =
        Absorption.absorb(%{
          total_units: 200,
          active_inventory: 120,
          base_monthly_sales_rate: 10
        })

      # sellout base: 200 / 10 = 20 months
      assert_in_delta with_total.base.sellout_months, 20.0, @delta
      # months_of_inventory still 12 (uses active_inventory)
      assert_in_delta with_total.base.months_of_inventory, 12.0, @delta

      {:ok, no_total} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})
      assert no_total.base.sellout_months == no_total.base.months_of_inventory
    end
  end

  describe "absorb/2 — scenario ordering" do
    test "absorption strictly increases bull > base > bear > stress > crisis" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})

      assert m.bull.monthly_absorption > m.base.monthly_absorption
      assert m.base.monthly_absorption > m.bear.monthly_absorption
      assert m.bear.monthly_absorption > m.stress.monthly_absorption
      assert m.stress.monthly_absorption > m.crisis.monthly_absorption
    end

    test "months_of_inventory strictly increases bull < base < bear < stress < crisis" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})

      assert m.bull.months_of_inventory < m.base.months_of_inventory
      assert m.base.months_of_inventory < m.bear.months_of_inventory
      assert m.bear.months_of_inventory < m.stress.months_of_inventory
      assert m.stress.months_of_inventory < m.crisis.months_of_inventory
    end

    test "recovery sits between bear and base (partial rebound)" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})

      assert m.bear.monthly_absorption < m.recovery.monthly_absorption
      assert m.recovery.monthly_absorption < m.base.monthly_absorption
    end

    test "liquidity tracks scenario: bull most liquid, crisis least" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})

      assert m.bull.liquidity_score > m.base.liquidity_score
      assert m.base.liquidity_score > m.bear.liquidity_score
      assert m.bear.liquidity_score > m.crisis.liquidity_score
      assert m.bull.liquidity_score >= 0.0 and m.bull.liquidity_score <= 1.0
      assert m.crisis.liquidity_score >= 0.0 and m.crisis.liquidity_score <= 1.0
    end
  end

  describe "absorb/2 — fail-closed div-by-zero" do
    test "zero base rate ⇒ flagged sentinel, no crash, no fabricated number" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 0})

      base = m.base
      assert base.rate_floored? == true
      assert base.monthly_absorption == 0.0
      # months figures are the flagged sentinel — explicitly "never clears",
      # not a fabricated finite estimate.
      assert base.months_of_inventory >= 1.0e6
      assert base.sellout_months >= 1.0e6
      # not NaN / not infinity
      assert is_float(base.months_of_inventory)
      refute base.months_of_inventory != base.months_of_inventory
    end

    test "every scenario flags when base rate is zero" do
      {:ok, m} = Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 0})
      assert Enum.all?(Map.values(m), fn %Scenario{rate_floored?: f} -> f end)
    end

    test "missing base rate ⇒ {:error, :missing_base_rate} (never invents a velocity)" do
      assert Absorption.absorb(%{active_inventory: 120}) == {:error, :missing_base_rate}
    end

    test "negative base rate ⇒ {:error, :negative_base_rate}" do
      assert Absorption.absorb(%{base_monthly_sales_rate: -3}) == {:error, :negative_base_rate}
    end
  end

  describe "from_business_plan/2 — fail-closed extraction" do
    test "no velocity/absorption assumption ⇒ {:error, :no_velocity_assumption}" do
      assumptions = [
        %{category: :pricing, value: Decimal.new("120000")},
        %{category: :timing, value: Decimal.new("11")}
      ]

      assert Absorption.from_business_plan(assumptions) == {:error, :no_velocity_assumption}
    end

    test "empty assumptions ⇒ {:error, :no_velocity_assumption}" do
      assert Absorption.from_business_plan([]) == {:error, :no_velocity_assumption}
    end

    test "velocity assumption present ⇒ {:ok, rate}" do
      assumptions = [
        %{category: :pricing, value: Decimal.new("120000")},
        %{category: :velocity, value: Decimal.new("8.5")}
      ]

      assert {:ok, rate} = Absorption.from_business_plan(assumptions)
      assert_in_delta rate, 8.5, @delta
    end

    test ":velocity wins over :absorption when both present" do
      assumptions = [
        %{category: :absorption, value: Decimal.new("6.0")},
        %{category: :velocity, value: Decimal.new("9.0")}
      ]

      assert {:ok, 9.0} = Absorption.from_business_plan(assumptions)
    end

    test "absorption assumption used when no velocity present" do
      assumptions = [%{category: :absorption, value: Decimal.new("6.0")}]
      assert {:ok, 6.0} = Absorption.from_business_plan(assumptions)
    end

    test "velocity assumption without a numeric value fails closed" do
      assumptions = [%{category: :velocity, value: nil}]

      assert Absorption.from_business_plan(assumptions) ==
               {:error, :velocity_assumption_without_value}
    end

    # Regression: a JSON-deserialized / ingest-pipeline assumption carries string
    # keys AND a string category value ("velocity"). Previously `category in
    # [:velocity, :absorption]` compared a string against atoms and never matched,
    # yielding a spurious {:error, :no_velocity_assumption} even though the velocity
    # assumption was present.
    test "string-keyed map with string category value is found (regression)" do
      assumptions = [
        %{"category" => "pricing", "value" => 120_000},
        %{"category" => "velocity", "value" => 8.5}
      ]

      assert {:ok, rate} = Absorption.from_business_plan(assumptions)
      assert_in_delta rate, 8.5, @delta
    end

    test "string-keyed absorption map used when no velocity present (regression)" do
      assumptions = [%{"category" => "absorption", "value" => 6.0}]
      assert {:ok, 6.0} = Absorption.from_business_plan(assumptions)
    end
  end

  describe "determinism" do
    test "identical inputs ⇒ identical profile" do
      inputs = %{total_units: 200, active_inventory: 120, base_monthly_sales_rate: 10}
      assert Absorption.absorb(inputs) == Absorption.absorb(inputs)
    end
  end

  describe "Zeleneč-shaped example (IO.inspect the table)" do
    test "prints the six-scenario absorption table" do
      # Zeleneč-shaped: a development phase with ~200 units total, ~120 still
      # standing, observed/BP velocity ~10 units/month.
      inputs = %{total_units: 200, active_inventory: 120, base_monthly_sales_rate: 10}
      {:ok, m} = Absorption.absorb(inputs)

      table =
        Absorption.scenario_order()
        |> Enum.map(fn scenario ->
          s = Map.fetch!(m, scenario)

          %{
            scenario: s.scenario,
            mult: s.multiplier,
            monthly: s.monthly_absorption,
            annual: s.annual_absorption,
            months_inv: s.months_of_inventory,
            sellout_mo: s.sellout_months,
            liquidity: s.liquidity_score
          }
        end)

      IO.inspect(table,
        label: "Absorption — Zeleneč (200 units / 120 standing / base 10 u/mo)",
        limit: :infinity
      )

      # sanity: six scenarios, all liquidity in [0,1]
      assert length(table) == 6
      assert Enum.all?(table, fn row -> row.liquidity >= 0.0 and row.liquidity <= 1.0 end)
    end
  end
end
