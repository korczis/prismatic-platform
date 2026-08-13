defmodule Prismatic.AIBridge.BudgetTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Budget

  doctest Prismatic.AIBridge.Budget

  test "charge rejects overflow and never mutates past cap" do
    b = Budget.new(max_tokens: 100)
    {:ok, b} = Budget.charge(b, :tokens, 100)
    assert b.tokens == 100
    assert {:error, {:budget_exceeded, :tokens}} = Budget.charge(b, :tokens, 1)
  end

  test "unlimited dimension (nil max) never blocks" do
    b = Budget.new(max_cost: nil)
    {:ok, b} = Budget.charge(b, :cost, 1_000_000.0)
    assert b.cost == 1_000_000.0
    refute Budget.exhausted?(b)
  end

  test "exhausted? true at cap and on passed deadline" do
    b = Budget.new(max_turns: 1)
    {:ok, b} = Budget.charge(b, :turns, 1)
    assert Budget.exhausted?(b)

    past = ~U[2000-01-01 00:00:00Z]
    now = ~U[2030-01-01 00:00:00Z]
    b2 = Budget.new(deadline_at: past)
    assert Budget.exhausted?(b2, now)
  end

  test "remaining reports headroom" do
    b = Budget.new(max_turns: 5)
    {:ok, b} = Budget.charge(b, :turns, 2)
    assert Budget.remaining(b).turns == 3
  end

  test "a rejected charge leaves the budget untouched" do
    b = Budget.new(max_tokens: 10)
    {:ok, charged} = Budget.charge(b, :tokens, 10)
    assert {:error, {:budget_exceeded, :tokens}} = Budget.charge(charged, :tokens, 5)
    # The caller keeps the pre-charge value; a refused charge must not partially apply.
    assert charged.tokens == 10
  end
end
