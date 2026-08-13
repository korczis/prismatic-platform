defmodule Prismatic.AIBridge.PropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.AIBridge.{Budget, Mission, Reconciler, StateMachine}

  property "budget counters never exceed cap and never go negative" do
    check all(
            cap <- integer(1..1000),
            charges <- list_of(integer(0..500), max_length: 20)
          ) do
      budget = Budget.new(max_tokens: cap)

      final =
        Enum.reduce(charges, budget, fn amount, acc ->
          case Budget.charge(acc, :tokens, amount) do
            {:ok, next} ->
              assert next.tokens <= cap
              assert next.tokens >= 0
              next

            {:error, {:budget_exceeded, :tokens}} ->
              # rejected charge leaves the counter untouched
              acc
          end
        end)

      assert final.tokens <= cap
      assert final.tokens >= 0
    end
  end

  property "terminal statuses have no outgoing transitions" do
    check all(status <- member_of(Mission.terminal_statuses())) do
      assert StateMachine.allowed(status) == []

      check_target = Enum.random(Mission.statuses())
      refute StateMachine.valid_transition?(status, check_target)
    end
  end

  property "valid_transition? is consistent with allowed/1" do
    check all(
            from <- member_of(Mission.statuses()),
            to <- member_of(Mission.statuses())
          ) do
      assert StateMachine.valid_transition?(from, to) == to in StateMachine.allowed(from)
    end
  end

  property "non-terminal, reversible statuses always allow pause and cancel" do
    # :merged is non-terminal (it goes on to :post_merge_verification) but past
    # the point of no return: the changes are in the base branch and nothing
    # here reverts them, so it is deliberately excluded from the universal
    # pause/cancel edges. See StateMachine's @irreversible.
    # :paused is excluded for the obvious reason — a paused mission resumes, it
    # does not pause again — and :merged because it is past the point of no
    # return; both are the source of truth in StateMachine.pausable_statuses/0.
    reversible = Mission.statuses() -- (Mission.terminal_statuses() ++ [:merged, :paused])

    check all(status <- member_of(reversible)) do
      allowed = StateMachine.allowed(status)
      assert :paused in allowed
      assert :cancelled in allowed
    end
  end

  property "dedupe is idempotent for the same finding set" do
    finding_gen =
      gen all(
            kind <- string(:alphanumeric, min_length: 1, max_length: 8),
            detail <- string(:alphanumeric, max_length: 12)
          ) do
        %{"kind" => kind, "detail" => detail}
      end

    check all(findings <- list_of(finding_gen, max_length: 15)) do
      {fresh, seen} = Reconciler.dedupe(findings, MapSet.new())
      # every fresh finding is unique by fingerprint
      fps = Enum.map(fresh, &Reconciler.fingerprint/1)
      assert length(fps) == length(Enum.uniq(fps))
      # re-running against the accumulated seen set yields nothing new
      {again, _seen} = Reconciler.dedupe(findings, seen)
      assert again == []
    end
  end

  property "reconcile actionable set excludes false positives and out-of-scope" do
    finding_gen =
      gen all(
            kind <- string(:alphanumeric, min_length: 1, max_length: 6),
            fp <- boolean(),
            oos <- boolean(),
            sev <- member_of(["blocking", "minor", nil])
          ) do
        base = %{"kind" => kind}
        base = if fp, do: Map.put(base, "false_positive", true), else: base
        base = if oos, do: Map.put(base, "out_of_scope", true), else: base
        if sev, do: Map.put(base, "severity", sev), else: base
      end

    check all(findings <- list_of(finding_gen, max_length: 15)) do
      %{actionable: actionable} = Reconciler.reconcile(findings)

      assert Enum.all?(actionable, fn f ->
               Reconciler.classify(f) in [:valid_blocking, :valid_non_blocking]
             end)
    end
  end
end
