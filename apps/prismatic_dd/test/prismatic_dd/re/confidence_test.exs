defmodule PrismaticDd.RE.ConfidenceTest do
  @moduledoc """
  Pure tests for deterministic confidence propagation and contradiction weight.

  All examples are hand-computed and asserted with a small delta. No repo.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Confidence

  doctest PrismaticDd.RE.Confidence

  @delta 1.0e-9

  describe "propagate/2" do
    test "product of edge confidences × min source reliability" do
      path = [
        %{confidence: 0.9, evidence_ref: %{source_id: "a"}},
        %{confidence: 0.8, evidence_ref: %{source_id: "b"}}
      ]

      reliabilities = %{"a" => 0.7, "b" => 0.5}

      # edge_product = 0.9 * 0.8 = 0.72
      # min reliability = min(0.7, 0.5) = 0.5
      # => 0.72 * 0.5 = 0.36
      assert_in_delta Confidence.propagate(path, reliabilities), 0.36, @delta
    end

    test "weakest-link: one unreliable source caps the chain" do
      path = [
        %{confidence: 1.0, evidence_ref: %{source_id: "good"}},
        %{confidence: 1.0, evidence_ref: %{source_id: "bad"}}
      ]

      assert_in_delta Confidence.propagate(path, %{"good" => 0.99, "bad" => 0.1}), 0.1, @delta
    end

    test "F7: cited-but-unknown source uses conservative neutral 0.5, not 1.0" do
      # A cited source absent from the reliabilities map must NOT inflate the
      # chain to its most-favourable value. edge_product 0.5 × neutral 0.5 = 0.25.
      path = [%{confidence: 0.5, evidence_ref: %{source_id: "unlisted"}}]
      assert_in_delta Confidence.propagate(path, %{}), 0.25, @delta
    end

    test "path with no cited sources (no source_id) uses reliability 1.0" do
      # No source_id at all ⇒ nothing to look up ⇒ factor 1.0 (distinct from the
      # cited-but-unknown case above). 0.6 × 0.5 = 0.30.
      path = [%{confidence: 0.6}, %{confidence: 0.5}]
      assert_in_delta Confidence.propagate(path, %{}), 0.3, @delta
    end

    test "empty path yields 0.0" do
      assert Confidence.propagate([], %{"a" => 1.0}) == 0.0
    end

    test "deterministic: same inputs, same output" do
      path = [%{confidence: 0.7, evidence_ref: %{source_id: "a"}}]
      r = %{"a" => 0.9}
      assert Confidence.propagate(path, r) == Confidence.propagate(path, r)
    end
  end

  describe "contradiction_weight/1" do
    test "normalized net agreement on a hand example" do
      sup = [%{confidence: 0.9, evidence_ref: %{source_id: "a"}}]
      con = [%{confidence: 0.6, evidence_ref: %{source_id: "b"}}]
      reliabilities = %{"a" => 1.0, "b" => 1.0}

      # S = 0.9*1.0 = 0.9 ; C = 0.6*1.0 = 0.6
      # (S - C)/(S + C) = 0.3 / 1.5 = 0.2
      assert_in_delta Confidence.contradiction_weight(%{
                        supporting: sup,
                        contradicting: con,
                        reliabilities: reliabilities
                      }),
                      0.2,
                      @delta
    end

    test "only support => +1.0" do
      sup = [%{confidence: 0.8, evidence_ref: %{source_id: "a"}}]

      assert_in_delta Confidence.contradiction_weight(%{supporting: sup, contradicting: []}),
                      1.0,
                      @delta
    end

    test "only contradiction => -1.0" do
      con = [%{confidence: 0.7, evidence_ref: %{source_id: "b"}}]

      assert_in_delta Confidence.contradiction_weight(%{supporting: [], contradicting: con}),
                      -1.0,
                      @delta
    end

    test "no evidence => 0.0" do
      assert Confidence.contradiction_weight(%{supporting: [], contradicting: []}) == 0.0
    end

    test "F7 — a contradicting edge from an UNKNOWN source does not get full weight" do
      # A known supporting source (reliability 1.0) vs a contradicting edge whose
      # source is cited but absent from the map. Fail-open (default 1.0) would let
      # the unknown contradiction balance the support to 0.0. With the conservative
      # 0.5 default the unknown contradiction is discounted, so the net stays net-
      # positive (support outweighs the discounted contradiction).
      sup = [%{confidence: 1.0, evidence_ref: %{source_id: "known"}}]
      con = [%{confidence: 1.0, evidence_ref: %{source_id: "unknown"}}]

      weight =
        Confidence.contradiction_weight(%{
          supporting: sup,
          contradicting: con,
          reliabilities: %{"known" => 1.0}
        })

      # S = 1.0×1.0 = 1.0 ; C = 1.0×0.5 = 0.5 ⇒ (1.0−0.5)/1.5 = 0.3333…
      assert_in_delta weight, 0.33333333, 1.0e-6
      # Strictly less favourable-to-contradiction than the old fail-open 0.0.
      assert weight > 0.0
    end

    test "source reliability discounts weights" do
      sup = [%{confidence: 1.0, evidence_ref: %{source_id: "weak"}}]
      con = [%{confidence: 1.0, evidence_ref: %{source_id: "strong"}}]
      reliabilities = %{"weak" => 0.2, "strong" => 1.0}

      # S = 1.0*0.2 = 0.2 ; C = 1.0*1.0 = 1.0
      # (0.2 - 1.0)/(0.2 + 1.0) = -0.8 / 1.2 = -0.6666...
      assert_in_delta Confidence.contradiction_weight(%{
                        supporting: sup,
                        contradicting: con,
                        reliabilities: reliabilities
                      }),
                      -0.6666666666,
                      1.0e-6
    end
  end
end
