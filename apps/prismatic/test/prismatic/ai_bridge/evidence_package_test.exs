defmodule Prismatic.AIBridge.EvidencePackageTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Claim
  alias Prismatic.AIBridge.EvidencePackage
  alias Prismatic.AIBridge.GateResult
  alias Prismatic.AIBridge.Mission
  alias Prismatic.AIBridge.Store.Memory

  setup do
    {:ok, ref} = Memory.start_link()
    {:ok, store: {Memory, ref}, ref: ref}
  end

  defp verified_claim(statement, artifact_ids) do
    {:ok, claim} =
      statement
      |> Claim.new(evidence_artifact_ids: artifact_ids)
      |> Claim.verify(artifact_ids, "verifier")

    claim
  end

  test "a criterion with no supporting evidence stays unverified and blocks completion",
       %{store: store, ref: _ref} do
    mission = Mission.new(title: "m", acceptance_criteria: ["resume must be idempotent"])

    package = EvidencePackage.build(mission, store)

    assert [%{status: :unverified, evidence: []}] = package.acceptance_criteria
    refute EvidencePackage.complete?(package)
  end

  test "a verified claim sharing vocabulary with a criterion supplies its evidence",
       %{store: store, ref: ref} do
    mission = Mission.new(title: "m", acceptance_criteria: ["resume must be idempotent"])
    :ok = Memory.put(ref, mission.id, :claims, verified_claim("resume is idempotent", ["a1"]))

    package = EvidencePackage.build(mission, store)

    assert [%{status: :verified, evidence: ["artifact://a1"]}] = package.acceptance_criteria
    assert EvidencePackage.complete?(package)
  end

  test "an unverified claim contributes no evidence", %{store: store, ref: ref} do
    mission = Mission.new(title: "m", acceptance_criteria: ["resume must be idempotent"])
    :ok = Memory.put(ref, mission.id, :claims, Claim.new("resume is idempotent"))

    package = EvidencePackage.build(mission, store)

    assert [%{status: :unverified}] = package.acceptance_criteria
    refute EvidencePackage.complete?(package)
  end

  test "a blocking required gate keeps the package incomplete even with every criterion met",
       %{store: store, ref: ref} do
    mission = Mission.new(title: "m", acceptance_criteria: ["resume must be idempotent"])
    :ok = Memory.put(ref, mission.id, :claims, verified_claim("resume is idempotent", ["a1"]))
    :ok = Memory.put(ref, mission.id, :gates, GateResult.new("credo", :failed, required: true))

    package = EvidencePackage.build(mission, store)

    assert Enum.all?(package.acceptance_criteria, &(&1.status == :verified))

    refute EvidencePackage.complete?(package),
           "a required failing gate must veto merge readiness"
  end

  test "a passed gate can itself satisfy a criterion", %{store: store, ref: ref} do
    mission = Mission.new(title: "m", acceptance_criteria: ["credo must pass"])
    :ok = Memory.put(ref, mission.id, :gates, GateResult.new("credo", :passed, required: true))

    package = EvidencePackage.build(mission, store)

    assert [%{status: :verified, evidence: ["gate://credo"]}] = package.acceptance_criteria
    assert EvidencePackage.complete?(package)
  end

  test "a mission with no acceptance criteria is never complete", %{store: store} do
    # Otherwise "all criteria verified" would hold vacuously and an empty
    # mission would present itself as merge-ready.
    mission = Mission.new(title: "m", acceptance_criteria: [])

    package = EvidencePackage.build(mission, store)

    assert package.acceptance_criteria == []
    refute EvidencePackage.complete?(package)
  end
end
