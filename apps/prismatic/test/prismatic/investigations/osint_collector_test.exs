defmodule Prismatic.Investigations.OsintCollectorTest do
  @moduledoc """
  Tests for `OsintCollector`: agent routing by identifier type, known-agent
  lookup (pure/deterministic), and the ADR-028 artifact_hash ->
  IRResult.artifact_hashes extraction in `create_ir_result/3` (made
  non-private for exactly this — see the function's own comment). That
  extraction previously had zero deterministic coverage: the only test
  exercising it went through a real ARES call
  (`Prismatic.Investigations.GoldenPathCustodyWalkTest`, `:live_network`),
  and `report_synthesizer_test.exs` bypasses it entirely by inserting
  IRResult rows directly with `artifact_hashes` pre-set (per AI review
  gate finding, P1/tests). This module calls `create_ir_result/3` directly
  with a synthetic agent result map, so a key-name typo in the extraction
  itself would fail here without needing network access.

  `Prismatic.DataCase` (not plain `ExUnit.Case`) because the artifact_hash
  tests persist a real IRResult row.
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Investigations
  alias Prismatic.Investigations.OsintCollector

  defp create_run!(identifier \\ "12345678") do
    {:ok, case_record} =
      Investigations.create_case(%{identifier: identifier, identifier_type: :ico})

    {:ok, run} = Investigations.start_epistemic_run(case_record)
    run
  end

  describe "get_agents_for_type/1" do
    test "routes :ico to the Czech business intelligence agent" do
      assert OsintCollector.get_agents_for_type(:ico) == [
               "czech-business-intelligence-specialist",
               "osint-engines-specialist"
             ]
    end

    test "routes :email to the email intelligence agents" do
      agents = OsintCollector.get_agents_for_type(:email)
      assert "email-intelligence-specialist" in agents
      assert "osint-engines-specialist" in agents
    end

    test "falls back to the generic OSINT engine for an unmapped atom" do
      assert OsintCollector.get_agents_for_type(:some_unmapped_type) == [
               "osint-engines-specialist"
             ]
    end

    test "falls back to the generic OSINT engine for a non-atom input" do
      assert OsintCollector.get_agents_for_type("ico") == ["osint-engines-specialist"]
      assert OsintCollector.get_agents_for_type(nil) == ["osint-engines-specialist"]
    end
  end

  describe "agent_available?/1" do
    test "the Czech business intelligence agent used by the IČO Golden Path is known" do
      assert OsintCollector.agent_available?("czech-business-intelligence-specialist")
    end

    test "an unregistered agent id is not available" do
      refute OsintCollector.agent_available?("totally-made-up-specialist")
    end
  end

  describe "create_ir_result/3 - ADR-028 artifact_hash propagation" do
    test "copies data[:artifact_hash] into the persisted IRResult.artifact_hashes" do
      run = create_run!()

      agent_result = %{
        artifact_type: :osint_data,
        confidence: 0.9,
        artifact_hash: String.duplicate("ab", 32),
        data: %{"ico" => "12345678", "company_name" => "ACME s.r.o.", "is_active" => true}
      }

      assert {:ok, ir_result} =
               OsintCollector.create_ir_result(
                 run.id,
                 "czech-business-intelligence-specialist",
                 agent_result
               )

      assert ir_result.artifact_hashes == [
               String.duplicate("ab", 32)
             ]
    end

    test "produces an empty artifact_hashes list when the agent result has no artifact_hash" do
      run = create_run!()

      agent_result = %{
        artifact_type: :osint_data,
        confidence: 0.9,
        data: %{"ico" => "12345678", "company_name" => "ACME s.r.o."}
      }

      assert {:ok, ir_result} =
               OsintCollector.create_ir_result(
                 run.id,
                 "czech-business-intelligence-specialist",
                 agent_result
               )

      assert ir_result.artifact_hashes == []
    end

    test "ignores a non-binary or empty-string artifact_hash rather than persisting it" do
      run = create_run!()

      for bad_hash <- [nil, "", 123, %{}] do
        agent_result = %{data: %{"probe" => true}, artifact_hash: bad_hash}

        assert {:ok, ir_result} =
                 OsintCollector.create_ir_result(
                   run.id,
                   "czech-business-intelligence-specialist",
                   agent_result
                 )

        assert ir_result.artifact_hashes == []
      end
    end
  end
end
