defmodule Prismatic.AutoCrawler.EvidenceLedgerTest do
  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.EvidenceLedger

  setup do
    {:ok, pid} = EvidenceLedger.start_link(name: nil)
    %{ledger: pid}
  end

  test "module loaded" do
    assert Code.ensure_loaded?(EvidenceLedger)
  end

  test "records evidence of a supported type", %{ledger: ledger} do
    assert {:ok, evidence_id} =
             EvidenceLedger.record_evidence(ledger, :source, %{url: "https://example.com"})

    assert is_binary(evidence_id)
  end

  # Regression: handle_call({:record_evidence, ...}) used to swallow every failure
  # via a bare `rescue e ->`. store_evidence_object/2 calls
  # `Map.update!(state.stats.evidence_by_type, evidence_type, &(&1 + 1))`, which
  # raises KeyError when evidence_type isn't one of the six statically-configured
  # @evidence_types. The typed rescue must still catch that known failure mode
  # (a caller passing an evidence_type that violates the evidence_type() contract
  # only enforced by @spec, not at runtime) and keep the GenServer alive.
  test "returns {:error, :recording_failed} for an unsupported evidence_type instead of crashing",
       %{ledger: ledger} do
    assert {:error, :recording_failed} =
             EvidenceLedger.record_evidence(ledger, :not_a_real_type, %{})

    # GenServer must still be alive and usable after the rescued failure.
    assert Process.alive?(ledger)
    assert {:ok, _evidence_id} = EvidenceLedger.record_evidence(ledger, :source, %{})
  end
end
