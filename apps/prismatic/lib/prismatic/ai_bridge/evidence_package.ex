defmodule Prismatic.AIBridge.EvidencePackage do
  @moduledoc """
  Assemble a merge-readiness evidence package for a mission.

  Maps every acceptance criterion to supporting evidence (verified claims and
  passed gates), and reports whether the package is complete: all criteria
  mapped to evidence and no required gate blocking. A mission must not be
  marked merge-ready unless `complete?/1` holds.
  """

  alias Prismatic.AIBridge.{GateResult, Mission, Store}

  @type criterion_evidence :: %{
          criterion: String.t(),
          status: :verified | :unverified,
          evidence: [String.t()]
        }

  @type t :: %{
          mission_id: String.t(),
          title: String.t(),
          acceptance_criteria: [criterion_evidence()],
          gates: [map()],
          claims: [map()],
          artifacts: [map()],
          complete: boolean()
        }

  @doc """
  Build the evidence package from persisted mission state.

  `store` is `{module, ref}` implementing `Prismatic.AIBridge.Store`.
  """
  @spec build(Mission.t(), {module(), Store.ref()}) :: t()
  def build(%Mission{} = mission, {store_mod, ref}) do
    claims = store_mod.list(ref, mission.id, :claims)
    gates = store_mod.list(ref, mission.id, :gates)
    artifacts = store_mod.list(ref, mission.id, :artifacts)

    verified_claims = Enum.filter(claims, fn c -> c.status == :verified end)
    passed_gate_names = gates |> Enum.filter(&GateResult.passed?/1) |> Enum.map(& &1.gate)

    criteria = map_criteria(mission.acceptance_criteria, verified_claims, passed_gate_names)

    no_blocking_gate = not Enum.any?(gates, &GateResult.blocks_merge?/1)
    all_criteria_met = criteria != [] and Enum.all?(criteria, fn c -> c.status == :verified end)

    %{
      mission_id: mission.id,
      title: mission.title,
      acceptance_criteria: criteria,
      gates: Enum.map(gates, &Map.take(&1, [:gate, :status, :exit_code])),
      claims: Enum.map(verified_claims, &Map.take(&1, [:id, :statement, :evidence_artifact_ids])),
      artifacts: Enum.map(artifacts, &Map.take(&1, [:id, :kind, :name, :sha256])),
      complete: no_blocking_gate and all_criteria_met
    }
  end

  @doc "Return `true` when the package satisfies all merge-readiness conditions."
  @spec complete?(t()) :: boolean()
  def complete?(%{complete: complete}), do: complete

  defp map_criteria(criteria, verified_claims, passed_gate_names) do
    Enum.map(criteria, fn criterion ->
      claim_evidence =
        verified_claims
        |> Enum.filter(fn c -> relates?(criterion, c.statement) end)
        |> Enum.flat_map(fn c -> Enum.map(c.evidence_artifact_ids, &("artifact://" <> &1)) end)

      gate_evidence =
        passed_gate_names
        |> Enum.filter(fn gate -> relates?(criterion, gate) end)
        |> Enum.map(&("gate://" <> &1))

      evidence = Enum.uniq(claim_evidence ++ gate_evidence)
      status = if evidence == [], do: :unverified, else: :verified

      %{criterion: criterion, status: status, evidence: evidence}
    end)
  end

  # A lightweight relatedness heuristic: shared significant token (>= 4 chars),
  # case-insensitive. The Ecto expansion replaces this with explicit criterion↔
  # claim/gate links recorded during the run.
  #
  # ⚠️ This is the known weak point of the merge gate, and it fails OPEN, not
  # closed: one coincidental shared word ("tests", "database", "report") is
  # enough to mark a criterion verified by evidence that has nothing to do with
  # it. Tightening the threshold does not fix it either — a passing gate is
  # legitimately named with a single short token ("credo"), so requiring two
  # shared tokens would reject real matches while still admitting coincidental
  # ones. Only explicit links recorded at the moment a claim or gate is produced
  # actually solve this.
  #
  # Until then, `complete?/1` means "nothing obviously missing", not "verified
  # merge-ready", and a human approver remains the real gate for autonomously
  # produced changes (T11/T13 in the threat model).
  defp relates?(criterion, text) do
    a = tokens(criterion)
    b = tokens(text)
    not MapSet.disjoint?(a, b)
  end

  defp tokens(text) do
    text
    |> String.downcase()
    |> String.split(~r/[^a-z0-9]+/, trim: true)
    |> Enum.filter(fn t -> String.length(t) >= 4 end)
    |> MapSet.new()
  end
end
