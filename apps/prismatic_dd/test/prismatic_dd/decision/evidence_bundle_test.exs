defmodule PrismaticDd.Decision.EvidenceBundleTest do
  @moduledoc """
  Tests for the EvidenceBundle module - coverage, sparsity, freshness,
  contradiction detection, and sufficiency checks.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.EvidenceBundle

  defp make_evidence(category, direction, opts \\ []) do
    %{
      id: Keyword.get(opts, :id, Ecto.UUID.generate()),
      category: category,
      direction: direction,
      reliability: Keyword.get(opts, :reliability, 0.7),
      source_type: Keyword.get(opts, :source_type, "manual"),
      inserted_at: Keyword.get(opts, :inserted_at, DateTime.utc_now())
    }
  end

  describe "build/3" do
    test "builds bundle from empty evidence" do
      bundle = EvidenceBundle.build("dd", "Acme Corp", [])
      assert bundle.domain == "dd"
      assert bundle.subject == "Acme Corp"
      assert bundle.item_count == 0
      assert bundle.coverage_score == 0.0
      assert bundle.sparsity_score == 1.0
      assert bundle.freshness_score == 0.0
      assert bundle.contradiction_density == 0.0
    end

    test "computes correct item count" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "neutral")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.item_count == 3
    end

    test "computes coverage across categories" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "positive"),
        make_evidence("reputation", "neutral"),
        make_evidence("technical", "positive"),
        make_evidence("relationships", "neutral"),
        make_evidence("general", "positive")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.coverage_score == 1.0
    end

    test "coverage is partial when not all categories present" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.coverage_score > 0.0
      assert bundle.coverage_score < 1.0
    end

    test "detects contradictions within same category" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("legal", "negative"),
        make_evidence("financial", "positive")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert length(bundle.contradictions) == 1
      assert hd(bundle.contradictions).category == "legal"
      assert bundle.contradiction_density > 0.0
    end

    test "no contradictions when directions don't conflict" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("legal", "positive"),
        make_evidence("financial", "neutral")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.contradictions == []
      assert bundle.contradiction_density == 0.0
    end

    test "computes source diversity" do
      items = [
        make_evidence("legal", "positive", source_type: "public_record"),
        make_evidence("financial", "negative", source_type: "osint_finding"),
        make_evidence("integrity", "neutral", source_type: "investigation")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.source_diversity > 0.0
    end

    test "source diversity is 0.0 for single source type" do
      items = [
        make_evidence("legal", "positive", source_type: "manual"),
        make_evidence("financial", "negative", source_type: "manual")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.source_diversity == 0.0
    end

    test "freshness is high for recent evidence" do
      now = DateTime.utc_now()

      items = [
        make_evidence("legal", "positive", inserted_at: now),
        make_evidence("financial", "negative", inserted_at: now)
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.freshness_score > 0.9
    end

    test "freshness decreases with age" do
      old = DateTime.add(DateTime.utc_now(), -90 * 86_400, :second)

      items = [
        make_evidence("legal", "positive", inserted_at: old)
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.freshness_score < 0.5
    end

    test "category distribution is correct" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("legal", "negative"),
        make_evidence("financial", "neutral")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.category_distribution == %{"legal" => 2, "financial" => 1}
    end

    test "provenance summary tracks source types" do
      items = [
        make_evidence("legal", "positive", source_type: "osint_finding"),
        make_evidence("financial", "negative", source_type: "osint_finding"),
        make_evidence("integrity", "neutral", source_type: "manual")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.provenance_summary == %{"osint_finding" => 2, "manual" => 1}
    end
  end

  describe "sufficient?/1" do
    test "returns false for empty evidence" do
      bundle = EvidenceBundle.build("dd", "Subject", [])
      refute EvidenceBundle.sufficient?(bundle)
    end

    test "returns false for single item" do
      items = [make_evidence("legal", "positive")]
      bundle = EvidenceBundle.build("dd", "Subject", items)
      refute EvidenceBundle.sufficient?(bundle)
    end

    test "returns true for adequate evidence" do
      items = [
        make_evidence("legal", "positive"),
        make_evidence("financial", "negative"),
        make_evidence("integrity", "neutral"),
        make_evidence("reputation", "positive"),
        make_evidence("technical", "negative")
      ]

      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert EvidenceBundle.sufficient?(bundle)
    end
  end

  describe "edge cases" do
    test "handles evidence with nil category" do
      items = [%{category: nil, direction: "positive", reliability: 0.5, source_type: "manual"}]
      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.item_count == 1
    end

    test "handles evidence with nil inserted_at" do
      items = [%{category: "legal", direction: "positive", reliability: 0.5, source_type: "manual", inserted_at: nil}]
      bundle = EvidenceBundle.build("dd", "Subject", items)
      assert bundle.item_count == 1
      assert bundle.freshness_score == 0.5
    end
  end
end
