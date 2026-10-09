defmodule PrismaticOsintSocialMedia.ExecutionGrantTest do
  # Stops the supervised AuditLedger in one test.
  use ExUnit.Case, async: false

  alias PrismaticOsintSocialMedia.{AuditLedger, ExecutionGrant, NodeMac}

  @args ["ENG-01", "op-01", "cap.test", "https://t.example/1"]
  @params %{a: 1}

  defp issue(opts \\ []), do: apply(ExecutionGrant, :issue, @args ++ [@params, opts])

  defp verify(grant, now \\ DateTime.utc_now()),
    do: apply(ExecutionGrant, :verify, [grant | @args] ++ [@params, now])

  describe "issue/6" do
    test "binds every field and verifies" do
      grant = issue()

      assert %ExecutionGrant{engagement_id: "ENG-01", operator_id: "op-01"} = grant
      assert grant.capability == "cap.test" and grant.target == "https://t.example/1"
      assert grant.approved_by == nil and grant.signature =~ ~r/\A[0-9a-f]{64}\z/
      assert DateTime.diff(grant.expires_at, grant.approved_at) == 300
      assert :ok = verify(grant)
      refute ExecutionGrant.approval?(grant)
    end

    test "the TTL is an integer in 1..300 seconds" do
      assert DateTime.diff(issue(ttl_seconds: 1).expires_at, DateTime.utc_now()) <= 1

      for bad <- [0, -10, 301, 86_400, 1.5, "60", nil] do
        assert_raise ArgumentError, ~r/ttl_seconds/, fn -> issue(ttl_seconds: bad) end
      end
    end

    test "identity fields, params, options and approved_by are validated" do
      for {index, field} <- [
            {0, :engagement_id},
            {1, :operator_id},
            {2, :capability},
            {3, :target}
          ],
          bad <- [nil, "", :atom, 42] do
        args = List.replace_at(@args, index, bad)

        assert_raise ArgumentError, ~r/#{field}/, fn ->
          apply(ExecutionGrant, :issue, args ++ [@params, []])
        end
      end

      assert_raise ArgumentError, ~r/params/, fn ->
        apply(ExecutionGrant, :issue, @args ++ [[a: 1], []])
      end

      assert_raise ArgumentError, ~r/opts/, fn -> issue(%{ttl_seconds: 1}) end
      assert_raise ArgumentError, ~r/approved_by/, fn -> issue(approved_by: "") end
      # a non-empty approver too: approval grants come only from issue_approval/7
      assert_raise ArgumentError, ~r/approved_by/, fn -> issue(approved_by: "lead") end
    end

    test "without a node key issue/6 raises SigningKeyError" do
      NodeMac.with_overrides([node_key: nil], fn ->
        assert_raise ExecutionGrant.SigningKeyError, fn -> issue() end
      end)
    end
  end

  describe "verify/7" do
    test "every bound field and every signed field is checked" do
      grant = issue()

      for {args, reason} <- [
            {List.replace_at(@args, 0, "ENG-02"), :grant_engagement_mismatch},
            {List.replace_at(@args, 1, "op-02"), :grant_operator_mismatch},
            {List.replace_at(@args, 2, "cap.other"), :grant_capability_mismatch},
            {List.replace_at(@args, 3, "https://t.example/2"), :grant_target_mismatch}
          ] do
        assert {:error, ^reason} = apply(ExecutionGrant, :verify, [grant | args] ++ [@params])
      end

      assert {:error, :grant_parameters_tampered} =
               apply(ExecutionGrant, :verify, [grant | @args] ++ [%{a: 2}])

      for tampered <- [
            %{grant | approved_by: "someone"},
            %{grant | approved_at: DateTime.add(grant.approved_at, -60, :second)},
            %{grant | nonce: "00"},
            %{grant | grant_id: "grant-other"},
            %{grant | expires_at: DateTime.add(grant.expires_at, 60, :second)},
            %{grant | signature: ""},
            %{grant | signature: String.duplicate("0", 64)},
            %{grant | signature: nil}
          ] do
        assert {:error, :grant_signature_invalid} = verify(tampered), inspect(tampered)
      end
    end

    test "valid through expires_at inclusive, expired after it" do
      grant = issue(ttl_seconds: 1)

      assert :ok = verify(grant, grant.expires_at)

      assert {:error, :grant_expired} =
               verify(grant, DateTime.add(grant.expires_at, 1, :microsecond))

      assert {:error, :grant_expired} = verify(%{grant | expires_at: nil})
    end

    test "a grant signed under another key is refused" do
      foreign =
        NodeMac.with_overrides([node_key: :crypto.strong_rand_bytes(32)], fn -> issue() end)

      assert {:error, :grant_signature_invalid} = verify(foreign)
    end

    test "without a node key verification fails closed" do
      grant = issue()

      NodeMac.with_overrides([node_key: nil], fn ->
        assert {:error, :grant_signing_key_unavailable} = verify(grant)
      end)
    end

    test "an unsigned or hand-built grant, or anything else, is refused" do
      hand_built = %{issue() | signature: ""}
      assert {:error, :grant_signature_invalid} = verify(hand_built)

      assert {:error, :invalid_grant} = verify(Map.from_struct(issue()))
      assert {:error, :invalid_grant} = verify(nil)
      assert {:error, :invalid_grant} = verify(issue(), "2026-01-01")
      refute ExecutionGrant.approval?(nil)
    end
  end

  describe "issue_approval/7" do
    defp approve(approver, opts \\ []),
      do: apply(ExecutionGrant, :issue_approval, @args ++ [@params, approver, opts])

    test "issues a signed approval grant and records it in the ledger" do
      assert {:ok, grant} = approve("lead")

      assert grant.approved_by == "lead"
      assert ExecutionGrant.approval?(grant)
      assert :ok = verify(grant)

      assert [entry] =
               "ENG-01"
               |> then(&AuditLedger.query_entries(authorization_id: &1, limit: :infinity))
               |> Enum.filter(&(&1.details[:grant_id] == grant.grant_id))

      assert entry.verdict == :approve and entry.approver == "lead"
      assert entry.details.approved_for == "op-01"
    end

    test "an empty approver, self-approval and a bad request are refused" do
      for bad <- [nil, "", "   ", :lead, 42, <<0xFF, 0xFE>>],
          do: assert({:error, :approver_required} = approve(bad))

      # the operator under another spelling is still the operator
      for self <- ["op-01", "OP-01", " op-01 ", "Op-01\n", "ｏｐ-01"],
          do: assert({:error, :self_approval} = approve(self))

      assert {:error, {:invalid_grant_field, :ttl_seconds}} = approve("lead", ttl_seconds: 900)
    end

    test "a ledger that is down: no grant, and no approval entry" do
      supervisor = PrismaticOsintSocialMedia.Supervisor
      :ok = Supervisor.terminate_child(supervisor, AuditLedger)

      {entry_id, _result} =
        try do
          assert {:error, {:audit_failed, {:ledger_unavailable, "approval-grant-" <> _ = id}}} =
                   approve("lead")

          {id, :refused}
        after
          {:ok, _pid} = Supervisor.restart_child(supervisor, AuditLedger)
        end

      assert :not_found = AuditLedger.lookup(entry_id)
    end

    test "a ledger that times out: outcome unknown, no grant, entry resolvable" do
      pid = Process.whereis(AuditLedger)
      :ok = :sys.suspend(pid)

      assert {:error, {:audit_outcome_unknown, "approval-grant-" <> _ = entry_id}} =
               approve("lead", audit_timeout: 50)

      :ok = :sys.resume(pid)

      # The documented case: the approval entry exists, but no grant was returned.
      assert {:ok, %AuditLedger{id: ^entry_id, verdict: :approve}} = AuditLedger.lookup(entry_id)
    end

    test "argument order: approver first, then self-approval, then fields" do
      # A non-binary operator equal to the approver is refused as no approver.
      assert {:error, :approver_required} =
               ExecutionGrant.issue_approval("ENG-01", :op, "cap.test", "t", %{}, :op)

      assert {:error, :approver_required} =
               ExecutionGrant.issue_approval("ENG-01", 42, "cap.test", "t", %{}, nil)

      assert {:error, {:invalid_grant_field, :operator_id}} =
               ExecutionGrant.issue_approval("ENG-01", 42, "cap.test", "t", %{}, "lead")

      assert {:error, {:invalid_grant_field, :audit_timeout}} = approve("lead", audit_timeout: -1)
    end

    test "approved_by is signed: removing or changing it invalidates the grant" do
      {:ok, grant} = approve("lead")

      for tampered <- [%{grant | approved_by: nil}, %{grant | approved_by: "other-lead"}] do
        assert {:error, :grant_signature_invalid} = verify(tampered)
      end
    end
  end

  describe "parameter hashing" do
    test "equal params verify however they were built" do
      big = Map.new(1..100, &{"k#{&1}", &1})
      grant = apply(ExecutionGrant, :issue, @args ++ [%{nested: big, list: [1, 2]}, []])

      rebuilt = %{list: [1, 2], nested: Map.new(Enum.reverse(1..100), &{"k#{&1}", &1})}
      round_tripped = rebuilt |> :erlang.term_to_binary() |> :erlang.binary_to_term([:safe])

      for params <- [rebuilt, round_tripped] do
        assert :ok = apply(ExecutionGrant, :verify, [grant | @args] ++ [params])
      end
    end
  end
end
