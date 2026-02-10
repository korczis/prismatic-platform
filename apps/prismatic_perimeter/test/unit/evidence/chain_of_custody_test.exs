defmodule PrismaticPerimeter.Evidence.ChainOfCustodyTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Evidence.ChainOfCustody module.

  Tests cover:
  - Recording custody actions (record_action/4)
  - Chain retrieval (get_chain/1)
  - Chain integrity verification (verify_chain/1)
  - Last entry retrieval (get_last_entry/1)
  - Statistics (stats/0)
  - Health check
  - Module contract verification
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Evidence.ChainOfCustody

  setup do
    # Start the ChainOfCustody GenServer for tests
    case GenServer.whereis(ChainOfCustody) do
      nil -> :ok
      pid ->
        GenServer.stop(pid, :normal, 5_000)
        Process.sleep(50)
    end

    {:ok, pid} = ChainOfCustody.start_link([])
    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    end)

    :ok
  end

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ChainOfCustody)
    end

    test "exports start_link/1" do
      assert function_exported?(ChainOfCustody, :start_link, 1)
    end

    test "exports record_action/4" do
      Code.ensure_loaded!(ChainOfCustody)
      functions = ChainOfCustody.__info__(:functions)
      assert {:record_action, 3} in functions or {:record_action, 4} in functions
    end

    test "exports get_chain/1" do
      assert function_exported?(ChainOfCustody, :get_chain, 1)
    end

    test "exports verify_chain/1" do
      assert function_exported?(ChainOfCustody, :verify_chain, 1)
    end

    test "exports get_last_entry/1" do
      assert function_exported?(ChainOfCustody, :get_last_entry, 1)
    end

    test "exports stats/0" do
      assert function_exported?(ChainOfCustody, :stats, 0)
    end

    test "exports health_check/0" do
      assert function_exported?(ChainOfCustody, :health_check, 0)
    end
  end

  # ==========================================================================
  # record_action/4
  # ==========================================================================

  describe "record_action/4" do
    test "records a valid custody action" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"
      {:ok, entry} = ChainOfCustody.record_action(evidence_id, :collected, "system")

      assert is_map(entry)
      assert entry.evidence_id == evidence_id
      assert entry.action == :collected
      assert entry.actor == "system"
      assert %DateTime{} = entry.timestamp
      assert is_binary(entry.hash)
      assert entry.previous_hash == nil  # First entry in chain
    end

    test "records action with metadata" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"
      metadata = %{reason: "initial collection", source: "scanner"}

      {:ok, entry} = ChainOfCustody.record_action(evidence_id, :collected, "system", metadata)

      assert entry.metadata == metadata
    end

    test "chains entries with previous hash" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"

      {:ok, entry1} = ChainOfCustody.record_action(evidence_id, :collected, "system")
      {:ok, entry2} = ChainOfCustody.record_action(evidence_id, :verified, "analyst")

      assert entry1.previous_hash == nil
      assert entry2.previous_hash == entry1.hash
    end

    test "returns error for invalid action" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"
      result = ChainOfCustody.record_action(evidence_id, :invalid_action, "system")

      assert {:error, :invalid_action} = result
    end

    test "generates unique entry IDs" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"

      {:ok, entry1} = ChainOfCustody.record_action(evidence_id, :collected, "system")
      {:ok, entry2} = ChainOfCustody.record_action(evidence_id, :verified, "analyst")

      assert entry1.id != entry2.id
    end

    test "generates cryptographic hash for entry" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"
      {:ok, entry} = ChainOfCustody.record_action(evidence_id, :collected, "system")

      # SHA-256 hex-encoded is 64 characters
      assert String.length(entry.hash) == 64
      assert Regex.match?(~r/^[0-9a-f]+$/, entry.hash)
    end
  end

  # ==========================================================================
  # get_chain/1
  # ==========================================================================

  describe "get_chain/1" do
    test "returns empty list for unknown evidence" do
      chain = ChainOfCustody.get_chain("nonexistent_evidence")
      assert chain == []
    end

    test "returns chain in chronological order" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"

      ChainOfCustody.record_action(evidence_id, :collected, "system")
      ChainOfCustody.record_action(evidence_id, :verified, "analyst")
      ChainOfCustody.record_action(evidence_id, :sealed, "supervisor")

      chain = ChainOfCustody.get_chain(evidence_id)

      assert length(chain) == 3
      assert Enum.at(chain, 0).action == :collected
      assert Enum.at(chain, 1).action == :verified
      assert Enum.at(chain, 2).action == :sealed
    end

    test "each entry references the previous hash" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"

      ChainOfCustody.record_action(evidence_id, :collected, "system")
      ChainOfCustody.record_action(evidence_id, :verified, "analyst")

      chain = ChainOfCustody.get_chain(evidence_id)

      first = Enum.at(chain, 0)
      second = Enum.at(chain, 1)

      assert first.previous_hash == nil
      assert second.previous_hash == first.hash
    end
  end

  # ==========================================================================
  # verify_chain/1
  # ==========================================================================

  describe "verify_chain/1" do
    test "returns true for empty chain" do
      assert ChainOfCustody.verify_chain("nonexistent") == true
    end

    test "returns true for single-entry chain" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"
      ChainOfCustody.record_action(evidence_id, :collected, "system")

      assert ChainOfCustody.verify_chain(evidence_id) == true
    end

    test "returns true for valid multi-entry chain" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"

      ChainOfCustody.record_action(evidence_id, :collected, "system")
      ChainOfCustody.record_action(evidence_id, :verified, "analyst")
      ChainOfCustody.record_action(evidence_id, :sealed, "supervisor")

      assert ChainOfCustody.verify_chain(evidence_id) == true
    end
  end

  # ==========================================================================
  # get_last_entry/1
  # ==========================================================================

  describe "get_last_entry/1" do
    test "returns nil for unknown evidence" do
      assert ChainOfCustody.get_last_entry("nonexistent") == nil
    end

    test "returns the most recent entry" do
      evidence_id = "ev_test_#{:erlang.unique_integer([:positive])}"

      ChainOfCustody.record_action(evidence_id, :collected, "system")
      ChainOfCustody.record_action(evidence_id, :verified, "analyst")
      ChainOfCustody.record_action(evidence_id, :sealed, "supervisor")

      last = ChainOfCustody.get_last_entry(evidence_id)

      assert last.action == :sealed
      assert last.actor == "supervisor"
    end
  end

  # ==========================================================================
  # stats/0
  # ==========================================================================

  describe "stats/0" do
    test "returns stats for empty tracker" do
      {:ok, stats} = ChainOfCustody.stats()

      assert stats.total_chains == 0
      assert stats.total_entries == 0
      assert stats.avg_chain_length == 0.0
    end

    test "tracks chain count" do
      ev1 = "ev_test_#{:erlang.unique_integer([:positive])}"
      ev2 = "ev_test_#{:erlang.unique_integer([:positive])}"

      ChainOfCustody.record_action(ev1, :collected, "system")
      ChainOfCustody.record_action(ev2, :collected, "system")

      {:ok, stats} = ChainOfCustody.stats()

      assert stats.total_chains == 2
      assert stats.total_entries == 2
    end

    test "calculates average chain length" do
      ev1 = "ev_test_#{:erlang.unique_integer([:positive])}"

      ChainOfCustody.record_action(ev1, :collected, "system")
      ChainOfCustody.record_action(ev1, :verified, "analyst")

      {:ok, stats} = ChainOfCustody.stats()

      assert stats.total_chains == 1
      assert stats.total_entries == 2
      assert stats.avg_chain_length == 2.0
    end
  end

  # ==========================================================================
  # health_check/0
  # ==========================================================================

  describe "health_check/0" do
    test "returns :ok" do
      assert ChainOfCustody.health_check() == :ok
    end
  end
end
