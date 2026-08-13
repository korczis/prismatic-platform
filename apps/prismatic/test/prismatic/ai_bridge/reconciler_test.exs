defmodule Prismatic.AIBridge.ReconcilerTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Reconciler

  doctest Prismatic.AIBridge.Reconciler

  test "dedupe removes already-seen fingerprints" do
    f1 = %{"kind" => "bug", "detail" => "nil"}
    f2 = %{"kind" => "bug", "detail" => "nil", "severity" => "blocking"}
    {fresh, seen} = Reconciler.dedupe([f1], MapSet.new())
    assert length(fresh) == 1
    {fresh2, _seen} = Reconciler.dedupe([f2], seen)
    assert fresh2 == []
  end

  test "reconcile flags blocking and filters non-actionable" do
    findings = [
      %{"kind" => "bug", "severity" => "blocking"},
      %{"kind" => "nit"},
      %{"kind" => "x", "false_positive" => true}
    ]

    result = Reconciler.reconcile(findings)
    assert result.blocking?
    assert length(result.actionable) == 2
  end

  test "no findings means nothing blocking and nothing actionable" do
    result = Reconciler.reconcile([])
    refute result.blocking?
    assert result.actionable == []
  end
end
