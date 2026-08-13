defmodule Prismatic.AIBridge.ClaimTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Claim

  doctest Prismatic.AIBridge.Claim

  test "cannot verify without evidence" do
    c = Claim.new("resume is idempotent")
    assert {:error, :no_evidence} = Claim.verify(c, [])
    assert c.status == :proposed
  end

  test "verifies with evidence and dedupes ids" do
    c = Claim.new("x", evidence_artifact_ids: ["a"])
    {:ok, c} = Claim.verify(c, ["a", "b"], "verifier")
    assert c.status == :verified
    assert Enum.sort(c.evidence_artifact_ids) == ["a", "b"]
    assert c.verified_by == "verifier"
  end

  test "contradict marks status and records link" do
    c = Claim.new("x") |> Claim.contradict("other")
    assert c.status == :contradicted
    assert "other" in c.contradicting_claim_ids
  end
end
