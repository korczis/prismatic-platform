defmodule PrismaticIssueIntel.EtsOwnerTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.{EtsOwner, Feedback, PatternEvolution}

  describe "owned_tables/0" do
    test "exposes both Phase-5 tables" do
      assert :iintel_feedback in EtsOwner.owned_tables()
      assert :iintel_pattern_history in EtsOwner.owned_tables()
    end
  end

  describe "supervised lifecycle" do
    test "tables exist after EtsOwner.ensure_tables/0" do
      assert :ok = EtsOwner.ensure_tables()
      assert :ets.whereis(:iintel_feedback) != :undefined
      assert :ets.whereis(:iintel_pattern_history) != :undefined
    end

    test "ensure_tables/0 recreates tables that have been deleted" do
      Feedback.reset_all()
      PatternEvolution.reset_all()

      assert :ok = EtsOwner.ensure_tables()
      assert :ets.whereis(:iintel_feedback) != :undefined
      assert :ets.whereis(:iintel_pattern_history) != :undefined
    end

    test "owner survives caller process death — tables remain usable" do
      EtsOwner.ensure_tables()

      task =
        Task.async(fn ->
          {:ok, _} = Feedback.record(Feedback.new("survive-1", :reviewer))
          :ok
        end)

      Task.await(task)

      # Caller task is dead, but the named table still has the record.
      assert Feedback.list("survive-1") |> length() == 1
      Feedback.clear("survive-1")
    end
  end
end
