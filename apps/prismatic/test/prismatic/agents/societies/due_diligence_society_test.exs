defmodule Prismatic.Agents.Societies.DueDiligenceSocietyTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Agents.Societies.DueDiligenceSociety

  alias Prismatic.Agents.Societies.DueDiligenceSociety
  alias Prismatic.OSINT.{Finding, Summary}

  @moduletag :dd_mvp

  describe "DueDiligenceSociety" do
    test "starts investigation and returns investigation_id" do
      {:ok, investigation_id} = DueDiligenceSociety.start("Test Corporation")

      assert is_binary(investigation_id)
      # UUID without dashes
      assert String.length(investigation_id) == 32
    end

    test "returns list of configured providers" do
      providers = DueDiligenceSociety.providers()

      assert is_list(providers)
      assert :stub_basic_profile in providers
    end

    test "investigation completes with findings from stub provider" do
      {:ok, investigation_id} = DueDiligenceSociety.start("REDACTED s.r.o.")

      # Subscribe to investigation events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")

      # Wait for findings to arrive
      findings = collect_findings([], 5)

      assert length(findings) == 5
      assert Enum.all?(findings, &Finding.valid?/1)

      # Wait for summary
      assert_receive {:dd_summary, ^investigation_id, summary}, 10_000

      assert %Summary{} = summary
      assert summary.investigation_id == investigation_id
      assert summary.recommendation in [:go, :no_go, :conditional_go]
      assert summary.findings_count == 5
    end

    test "handles map subject format" do
      subject = %{
        name: "Test Company Ltd",
        country: "UK"
      }

      {:ok, investigation_id} = DueDiligenceSociety.start(subject)

      assert is_binary(investigation_id)
    end

    test "get_status returns error for non-existent investigation" do
      fake_id = Prismatic.LLM.Agent.UUID.uuid4()

      assert {:error, :not_found} = DueDiligenceSociety.get_status(fake_id)
    end

    test "get_status returns still_running for active investigation" do
      {:ok, investigation_id} = DueDiligenceSociety.start("Quick Test")

      # Immediately query - should still be running
      assert {:error, :still_running} = DueDiligenceSociety.get_status(investigation_id)
    end

    test "get_status returns summary after completion" do
      {:ok, investigation_id} = DueDiligenceSociety.start("Completion Test")

      # Wait for completion
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")
      assert_receive {:dd_summary, ^investigation_id, _summary}, 10_000

      # Now status should be available
      assert {:ok, summary} = DueDiligenceSociety.get_status(investigation_id)
      assert %Summary{} = summary
    end
  end

  # Helper to collect findings
  defp collect_findings(findings, 0), do: findings

  defp collect_findings(findings, remaining) do
    receive do
      {:dd_finding, _id, finding} ->
        collect_findings([finding | findings], remaining - 1)
    after
      2000 ->
        # Timeout - return what we have
        findings
    end
  end
end
