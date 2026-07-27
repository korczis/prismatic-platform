defmodule Prismatic.Investigations.CustodyChainLinksTest do
  @moduledoc """
  Regression tests for ADR-028 W3 custody links on `ir_results`
  (`artifact_hashes`) and `epistemic_reports` (structured `claims`).
  """

  use ExUnit.Case, async: true

  alias Prismatic.Investigations.EpistemicReport
  alias Prismatic.Investigations.IRResult

  @valid_hash String.duplicate("cd", 32)
  @uuid Ecto.UUID.generate()

  describe "IRResult.artifact_hashes (ADR-028 W3)" do
    defp result_attrs(overrides) do
      Map.merge(
        %{
          run_id: @uuid,
          agent_id: "custody-agent",
          artifact_type: :analysis,
          confidence: 0.8,
          data: %{"finding" => "x"}
        },
        overrides
      )
    end

    test "accepts a list of valid SHA-256 hashes" do
      changeset = IRResult.changeset(%IRResult{}, result_attrs(%{artifact_hashes: [@valid_hash]}))

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :artifact_hashes) == [@valid_hash]
    end

    test "defaults to an empty list" do
      changeset = IRResult.changeset(%IRResult{}, result_attrs(%{}))

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :artifact_hashes) == []
    end

    test "rejects malformed hashes" do
      changeset =
        IRResult.changeset(%IRResult{}, result_attrs(%{artifact_hashes: ["not-a-hash"]}))

      refute changeset.valid?
      assert {msg, _} = changeset.errors[:artifact_hashes]
      assert msg =~ "SHA-256"
    end
  end

  describe "EpistemicReport.claims (ADR-028 W3)" do
    defp report_attrs(overrides) do
      Map.merge(
        %{
          case_id: @uuid,
          run_id: @uuid,
          summary: "Custody summary",
          sections: [%{title: "S1", content: "C1", confidence: 0.9}]
        },
        overrides
      )
    end

    test "report without claims is valid (grandfathered shape)" do
      changeset = EpistemicReport.changeset(%EpistemicReport{}, report_attrs(%{}))

      assert changeset.valid?
    end

    test "claim with text + artifact_hash is valid" do
      claims = [
        %{"text" => "Subject appears in insolvency register", "artifact_hash" => @valid_hash}
      ]

      changeset = EpistemicReport.changeset(%EpistemicReport{}, report_attrs(%{claims: claims}))

      assert changeset.valid?
    end

    test "claim with text + ir_result_id is valid" do
      claims = [%{"text" => "Derived risk level medium", "ir_result_id" => @uuid}]
      changeset = EpistemicReport.changeset(%EpistemicReport{}, report_attrs(%{claims: claims}))

      assert changeset.valid?
    end

    test "claim WITHOUT custody link is rejected" do
      claims = [%{"text" => "Unsupported claim"}]
      changeset = EpistemicReport.changeset(%EpistemicReport{}, report_attrs(%{claims: claims}))

      refute changeset.valid?
      assert {msg, _} = changeset.errors[:claims]
      assert msg =~ "custody link"
    end

    test "claim without text is rejected" do
      claims = [%{"artifact_hash" => @valid_hash}]
      changeset = EpistemicReport.changeset(%EpistemicReport{}, report_attrs(%{claims: claims}))

      refute changeset.valid?
    end

    test "error message pinpoints the offending claim index" do
      claims = [
        %{"text" => "OK claim", "artifact_hash" => @valid_hash},
        %{"text" => "Broken claim"}
      ]

      changeset = EpistemicReport.changeset(%EpistemicReport{}, report_attrs(%{claims: claims}))

      refute changeset.valid?
      assert {msg, _} = changeset.errors[:claims]
      assert msg =~ "index 1"
    end
  end
end
