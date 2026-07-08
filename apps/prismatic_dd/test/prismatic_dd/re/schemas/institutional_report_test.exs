defmodule PrismaticDd.RE.Schemas.InstitutionalReportTest do
  @moduledoc """
  Changeset + schema-shape tests for
  `PrismaticDd.RE.Schemas.InstitutionalReport`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.InstitutionalReport

  describe "changeset/2 — validity" do
    test "valid with required publisher + metric" do
      cs =
        InstitutionalReport.changeset(%InstitutionalReport{}, %{
          publisher: :cbre,
          metric: "Prague prime residential yield",
          value: Decimal.new("3.75"),
          unit: "percent",
          published_on: ~D[2026-01-15],
          coverage: "Prague"
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = InstitutionalReport.changeset(%InstitutionalReport{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :publisher)
      assert Keyword.has_key?(cs.errors, :metric)
    end

    test "empty metric ⇒ invalid" do
      cs = InstitutionalReport.changeset(%InstitutionalReport{}, %{publisher: :jll, metric: ""})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :metric)
    end

    test "unknown publisher ⇒ invalid" do
      cs =
        InstitutionalReport.changeset(%InstitutionalReport{}, %{publisher: :acme, metric: "x"})

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :publisher)
    end
  end

  describe "introspection" do
    test "publishers/0 includes the major institutional houses" do
      publishers = InstitutionalReport.publishers()
      assert :cbre in publishers
      assert :savills in publishers
      assert :jll in publishers
    end

    test "__schema__ source + fields" do
      assert InstitutionalReport.__schema__(:source) == "re_institutional_reports"
      fields = InstitutionalReport.__schema__(:fields)
      assert :publisher in fields
      assert :metric in fields
      assert :published_on in fields
    end
  end
end
