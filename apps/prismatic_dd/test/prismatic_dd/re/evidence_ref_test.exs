defmodule PrismaticDd.RE.EvidenceRefTest do
  @moduledoc """
  Pure tests for `PrismaticDd.RE.EvidenceRef` — the fail-closed provenance
  primitive. Exercises the three required fields, confidence range, key
  normalization (atom + string), and the `valid?/1` guard.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.EvidenceRef

  doctest PrismaticDd.RE.EvidenceRef

  @retrieved_at ~U[2026-06-16 10:00:00Z]

  describe "new/1 — success" do
    test "builds a ref from a keyword list" do
      assert {:ok, ref} =
               EvidenceRef.new(
                 source_id: "sreality",
                 retrieved_at: @retrieved_at,
                 confidence: 0.9,
                 source_kind: "scraper"
               )

      assert ref.source_id == "sreality"
      assert ref.confidence == 0.9
      assert ref.source_kind == "scraper"
      # optional unset fields are present as nil
      assert ref.source_url == nil
      assert ref.ref == nil
    end

    test "accepts string-keyed maps (normalized to atoms)" do
      assert {:ok, ref} =
               EvidenceRef.new(%{
                 "source_id" => "ares",
                 "retrieved_at" => @retrieved_at,
                 "confidence" => 1
               })

      assert ref.source_id == "ares"
      # confidence is coerced to float
      assert ref.confidence === 1.0
    end

    test "drops unknown keys without growing the atom table" do
      assert {:ok, ref} =
               EvidenceRef.new(%{
                 "source_id" => "x",
                 "retrieved_at" => @retrieved_at,
                 "confidence" => 0.5,
                 "totally_unknown_key_xyz" => "ignored"
               })

      refute Map.has_key?(ref, :totally_unknown_key_xyz)
    end
  end

  describe "new/1 — fail-closed" do
    test "missing source_id" do
      assert EvidenceRef.new(retrieved_at: @retrieved_at, confidence: 0.5) ==
               {:error, {:missing, :source_id}}
    end

    test "blank source_id" do
      assert EvidenceRef.new(source_id: "   ", retrieved_at: @retrieved_at, confidence: 0.5) ==
               {:error, {:missing, :source_id}}
    end

    test "missing retrieved_at" do
      assert EvidenceRef.new(source_id: "x", confidence: 0.5) ==
               {:error, {:missing, :retrieved_at}}
    end

    test "missing confidence" do
      assert EvidenceRef.new(source_id: "x", retrieved_at: @retrieved_at) ==
               {:error, {:missing, :confidence}}
    end

    test "confidence out of range" do
      assert EvidenceRef.new(source_id: "x", retrieved_at: @retrieved_at, confidence: 1.5) ==
               {:error, {:invalid_confidence, 1.5}}
    end

    test "non-map / non-keyword input" do
      assert EvidenceRef.new("nonsense") == {:error, {:invalid_evidence_ref, "nonsense"}}
    end
  end

  describe "valid?/1" do
    test "valid full ref" do
      assert EvidenceRef.valid?(%{
               source_id: "x",
               retrieved_at: @retrieved_at,
               confidence: 0.5
             })
    end

    test "missing retrieved_at ⇒ invalid" do
      refute EvidenceRef.valid?(%{source_id: "x", confidence: 0.5})
    end

    test "non-map ⇒ invalid" do
      refute EvidenceRef.valid?(nil)
      refute EvidenceRef.valid?("x")
    end
  end
end
