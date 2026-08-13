defmodule Prismatic.AIBridge.DecisionTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Decision

  doctest Prismatic.AIBridge.Decision

  test "decision records question and choice" do
    d = Decision.new("Where?", "prismatic app", rationale: "has Repo+Oban")
    assert d.decision == "prismatic app"
    assert d.status == :accepted
  end

  test "the rationale is preserved verbatim" do
    d = Decision.new("Why?", "because", rationale: "measured, not assumed")
    assert d.rationale == "measured, not assumed"
  end
end
