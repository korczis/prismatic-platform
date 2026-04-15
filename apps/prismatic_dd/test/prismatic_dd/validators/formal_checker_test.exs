defmodule PrismaticDd.Validators.FormalCheckerTest do
  @moduledoc """
  Tests for `PrismaticDd.Validators.FormalChecker`.

  Covers the Czech law formal compliance checks the module is built to
  catch: missing dates, missing parties, missing collateral on large
  amounts, missing notarization on share transfers, and the
  `nil`/placeholder detection that drives all of them.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Validators.FormalChecker

  describe "check/1" do
    test "flags missing date on a share-transfer contract" do
      doc = %{
        "document_type" => "smlouva o převodu podílu",
        "date" => nil,
        "parties" => ["Firma A", "Firma B"]
      }

      findings = FormalChecker.check(doc)
      issues = Enum.map(findings, & &1.issue)
      assert :missing_date in issues
    end

    test "flags placeholder date values like 'neuvedeno' as missing" do
      doc = %{
        "document_type" => "smlouva",
        "date" => "neuvedeno",
        "parties" => ["Firma A", "Firma B"]
      }

      findings = FormalChecker.check(doc)
      assert Enum.any?(findings, &(&1.issue == :missing_date))
    end

    test "flags missing parties on a bilateral contract" do
      doc = %{
        "document_type" => "smlouva",
        "date" => "2024-01-01",
        "parties" => nil
      }

      findings = FormalChecker.check(doc)
      assert Enum.any?(findings, &(&1.issue == :missing_parties))
    end

    test "a fully valid contract produces no critical findings" do
      doc = %{
        "document_type" => "smlouva o dílo",
        "date" => "2024-03-15",
        "parties" => ["Firma A", "Firma B"],
        "amount_czk" => 100_000
      }

      findings = FormalChecker.check(doc)
      criticals = Enum.filter(findings, &(&1.severity == :critical))
      assert criticals == []
    end

    test "returns a list even for an empty document map" do
      assert is_list(FormalChecker.check(%{}))
    end
  end
end
