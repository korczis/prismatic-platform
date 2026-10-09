defmodule PrismaticOsintSocialMedia.AuditLedgerTest do
  # Suspends and stops the supervised ledger.
  use ExUnit.Case, async: false

  alias PrismaticOsintSocialMedia.AuditLedger

  @supervisor PrismaticOsintSocialMedia.Supervisor

  defp entry(overrides \\ %{}) do
    Map.merge(
      %{
        operator: "op-test",
        target: "https://ledger.test/#{System.unique_integer([:positive])}",
        capability: "test.cap",
        verdict: :allow,
        authorization_id: "AUTH-LEDGER",
        result_status: :success
      },
      overrides
    )
  end

  test "records an entry and returns it" do
    sha = String.duplicate("ab", 32)
    attrs = entry(%{details: %{k: 1}, evidence_sha256: sha})
    assert {:ok, %AuditLedger{} = e} = AuditLedger.record(attrs)

    assert e.id =~ ~r/\Aaudit-[0-9a-f]{16}\z/
    assert e.target == attrs.target and e.details == %{k: 1} and e.evidence_sha256 == sha
    assert %DateTime{} = e.timestamp
    assert [^e] = AuditLedger.query_entries(target: attrs.target)
  end

  test "string keys are read like atom keys" do
    target = "https://ledger.test/string-keys"

    assert {:ok, %{target: ^target, verdict: :deny}} =
             AuditLedger.record(%{"target" => target, "verdict" => :deny})
  end

  test "defaults for missing fields" do
    assert {:ok, e} = AuditLedger.record(%{})

    assert {e.operator, e.target, e.capability, e.verdict} ==
             {"unknown", "unknown", "unknown", :unknown}

    assert e.result_status == :pending and e.details == %{}
  end

  test "a malformed entry is an error naming the field, never a crash" do
    for {field, bad} <- [
          operator: self(),
          target: %{},
          capability: 42,
          operator: nil,
          verdict: "allow",
          timestamp: "2026-01-01",
          result_status: :done,
          details: [k: 1]
        ] do
      assert {:error, {:invalid_entry, ^field}} = AuditLedger.record(entry(%{field => bad})),
             "#{field}: #{inspect(bad)}"
    end

    for bad <- [nil, [a: 1], "entry", URI.parse("x")] do
      assert {:error, {:invalid_entry, :attrs}} = AuditLedger.record(bad)
    end
  end

  describe "query_entries/1" do
    test "newest first, filtered before the limit" do
      target = "https://ledger.test/order"
      {:ok, first} = AuditLedger.record(entry(%{target: target}))
      {:ok, second} = AuditLedger.record(entry(%{target: target}))

      # Unrelated traffic after them cannot displace them.
      for _ <- 1..3, do: {:ok, _} = AuditLedger.record(entry())

      assert [^second, ^first] = AuditLedger.query_entries(target: target, limit: 2)
      assert [^second] = AuditLedger.query_entries(target: target, limit: 1)
      assert [] = AuditLedger.query_entries(target: target, limit: 0)
      assert [^second, ^first] = AuditLedger.query_entries(target: target, limit: :infinity)
    end

    test "filters by authorization_id" do
      id = "AUTH-#{System.unique_integer([:positive])}"
      {:ok, mine} = AuditLedger.record(entry(%{authorization_id: id}))
      {:ok, _other} = AuditLedger.record(entry())

      assert [^mine] = AuditLedger.query_entries(authorization_id: id, limit: :infinity)
    end

    test "malformed options are errors, and the ledger keeps running" do
      for {opts, option} <- [
            {[limit: -1], :limit},
            {[limit: "10"], :limit},
            {[limit: nil], :limit},
            {[timeout: :soon], :timeout},
            {[:limit], :opts},
            {%{limit: 1}, :opts}
          ] do
        assert {:error, {:invalid_query, ^option}} = AuditLedger.query_entries(opts),
               inspect(opts)
      end

      assert is_list(AuditLedger.query_entries(limit: 1))
    end
  end

  describe "an unavailable ledger" do
    test "not running: nothing is written, and the error carries the entry id" do
      :ok = Supervisor.terminate_child(@supervisor, AuditLedger)

      try do
        assert {:error, {:ledger_unavailable, "down-1"}} =
                 AuditLedger.record(entry(), entry_id: "down-1")

        assert {:error, :ledger_unavailable} = AuditLedger.query_entries()
        assert {:error, :ledger_unavailable} = AuditLedger.lookup("down-1")
      after
        {:ok, _pid} = Supervisor.restart_child(@supervisor, AuditLedger)
      end
    end

    test "not answering in time: an error, not an exit of the caller" do
      pid = Process.whereis(AuditLedger)
      :ok = :sys.suspend(pid)

      try do
        assert {:error, {:ledger_timeout, _id}} = AuditLedger.record(entry(), timeout: 50)
        assert {:error, :ledger_unavailable} = AuditLedger.query_entries(timeout: 50)
      after
        :ok = :sys.resume(pid)
      end
    end

    test "a timed-out write is resolved by lookup and not duplicated by a retry" do
      id = "timeout-#{System.unique_integer([:positive])}"
      attrs = entry(%{authorization_id: id})
      pid = Process.whereis(AuditLedger)
      :ok = :sys.suspend(pid)

      assert {:error, {:ledger_timeout, ^id}} =
               AuditLedger.record(attrs, entry_id: id, timeout: 50)

      :ok = :sys.resume(pid)

      # The request was still handled after the caller gave up.
      assert {:ok, %AuditLedger{id: ^id} = stored} = AuditLedger.lookup(id)

      # ...and its late reply was dropped: nothing reached the caller's mailbox.
      refute_received _late_reply
      assert {:ok, ^stored} = AuditLedger.record(attrs, entry_id: id)
      assert [^stored] = AuditLedger.query_entries(authorization_id: id, limit: :infinity)
    end
  end

  describe "entry ids" do
    test "a retry of the same entry returns the stored one and records nothing new" do
      id = "dup-#{System.unique_integer([:positive])}"
      attrs = entry(%{authorization_id: id})
      {:ok, first} = AuditLedger.record(attrs, entry_id: id)

      # built again later, as a retry after a timeout is: only the timestamp differs
      assert {:ok, ^first} = AuditLedger.record(attrs, entry_id: id)
      assert [^first] = AuditLedger.query_entries(authorization_id: id, limit: :infinity)
    end

    test "a different entry under a recorded id is a conflict, never a reported write" do
      id = "dup-#{System.unique_integer([:positive])}"
      attrs = entry(%{authorization_id: id})
      {:ok, first} = AuditLedger.record(attrs, entry_id: id)

      assert {:error, {:entry_conflict, ^id}} =
               AuditLedger.record(%{attrs | verdict: :deny}, entry_id: id)

      assert {:ok, ^first} = AuditLedger.lookup(id)
      assert [^first] = AuditLedger.query_entries(authorization_id: id, limit: :infinity)
    end

    test "lookup resolves an id; unknown ids and bad arguments are distinct" do
      {:ok, e} = AuditLedger.record(entry())
      assert {:ok, ^e} = AuditLedger.lookup(e.id)
      assert :not_found = AuditLedger.lookup("never-recorded")
      assert {:error, :invalid_entry_id} = AuditLedger.lookup(42)
      assert {:error, :invalid_entry_id} = AuditLedger.lookup("x", timeout: :soon)
    end

    test "a malformed entry_id or timeout is an invalid entry" do
      for opts <- [[entry_id: ""], [entry_id: 42], [entry_id: String.duplicate("x", 129)]] do
        assert {:error, {:invalid_entry, :entry_id}} = AuditLedger.record(entry(), opts)
      end

      assert {:error, {:invalid_entry, :timeout}} = AuditLedger.record(entry(), timeout: -1)
    end
  end

  describe "field types" do
    test "optional identity fields, the evidence hash and string sizes are validated" do
      for {field, bad} <- [
            authorization_id: 42,
            authority_type: %{},
            approver: self(),
            evidence_sha256: "ab",
            evidence_sha256: String.duplicate("AB", 32),
            evidence_sha256: 42,
            operator: String.duplicate("x", 4097)
          ] do
        assert {:error, {:invalid_entry, ^field}} = AuditLedger.record(entry(%{field => bad})),
               "#{field}: #{inspect(bad)}"
      end

      assert {:ok, e} = AuditLedger.record(entry(%{authorization_id: :atom_id, approver: :lead}))
      assert e.authorization_id == "atom_id" and e.approver == "lead"
    end

    test "query filters compare as strings, and a malformed filter is refused" do
      atom = :audit_ledger_filter_probe
      {:ok, e} = AuditLedger.record(entry(%{target: atom, operator: atom, capability: atom}))
      assert e.target == "audit_ledger_filter_probe"

      for filter <- [:target, :operator, :capability], value <- [atom, Atom.to_string(atom)] do
        assert e in AuditLedger.query_entries([{filter, value}, {:limit, :infinity}]),
               "#{filter}: #{inspect(value)}"
      end

      assert {:error, {:invalid_query, :target}} = AuditLedger.query_entries(target: 42)
      assert {:error, {:invalid_query, :operator}} = AuditLedger.query_entries(operator: %{})
    end
  end
end
