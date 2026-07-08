defmodule PrismaticDd.RE.BoardTest do
  @moduledoc """
  Pure (DB-free) tests for the Phase 9 board-intelligence engine.

  These exercise the adversarial committee layer with **real audit results** —
  the same Zeleneč Base 140 000 CZK/m² apartment fixture the Phase 8 audit
  engine uses — and assert which of the eight personas block, which raise
  concern, and that every interpolated figure comes from the `%AuditResult{}`.

  No repo: `challenges_for_assumption/2`, `build_matrix/1`, and `summary/1` are
  the pure core. The orchestration (`run_for_version/1`) is deliberately not
  exercised here so the deterministic logic is validated in isolation.

  The Base 140 000 case prints its full Board Challenge Matrix via `IO.inspect`
  so the board-relevant output is visible in the test log.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Audit
  alias PrismaticDd.RE.Audit.AuditResult
  alias PrismaticDd.RE.Board
  alias PrismaticDd.RE.Board.Challenge

  # --- Real board fixture (mirrors AuditTest) --------------------------------
  #
  # 35 Sreality asking observations, reliability-weighted median = 153 448
  # CZK/m². All carry source reliability 0.6, so the weighted median collapses to
  # the plain median; a symmetric ±tight spread keeps it exact and "adequate".
  @consensus 153_448.0
  @sreality_reliability 0.6

  defp sreality_observations do
    offsets =
      Enum.map(1..17, fn i -> -i * 180.0 end) ++
        [0.0] ++
        Enum.map(1..17, fn i -> i * 180.0 end)

    Enum.with_index(offsets, fn offset, idx ->
      %{
        id: "obs-#{idx}",
        source_id: "sreality",
        price_kind: :asking,
        price_per_m2: @consensus + offset,
        segment: "apartment",
        confidence: @sreality_reliability
      }
    end)
  end

  defp sreality_profile do
    [
      %{
        source_id: "sreality",
        reliability: @sreality_reliability,
        freshness: 0.9,
        coverage: 0.8,
        bias: 0.1,
        resolution: 0.7,
        independence: 0.8,
        consistency: 0.8
      }
    ]
  end

  defp apartment_assumption(value) do
    %{
      id: "assumption-apt-base",
      category: :pricing,
      label: "apartment",
      segment: "apartment",
      value: value,
      unit: "CZK/m2",
      scenario: :base
    }
  end

  defp audit(value),
    do:
      Audit.audit_assumption(
        apartment_assumption(value),
        sreality_observations(),
        sreality_profile()
      )

  defp by_persona(challenges) do
    Map.new(challenges, fn %Challenge{persona: p} = ch -> {p, ch} end)
  end

  # ===========================================================================

  describe "challenges_for_assumption/2 — structure" do
    test "produces exactly one challenge per persona (8), in order" do
      result = audit(140_000)
      challenges = Board.challenges_for_assumption(result, apartment_assumption(140_000))

      assert length(challenges) == 8
      assert Enum.map(challenges, & &1.persona) == Board.personas()

      for ch <- challenges do
        assert %Challenge{} = ch
        assert ch.severity in [:info, :concern, :blocker]
        # severity and approval_blocker can never disagree.
        is_blocker = ch.severity == :blocker
        assert is_blocker == ch.approval_blocker
        assert String.length(ch.question) > 0
        assert String.length(ch.objection) > 0
        assert String.length(ch.evidence_requested) > 0
      end
    end
  end

  describe "challenges_for_assumption/2 — :contradicted assumption" do
    test "cfo + risk_officer + credit_committee block; auditor demands evidence" do
      # 200 000 exceeds the achievable ceiling ⇒ :contradicted, contradiction 1.0.
      result = audit(200_000)
      assert result.status == :contradicted

      ch = by_persona(Board.challenges_for_assumption(result, apartment_assumption(200_000)))

      assert ch[:cfo].approval_blocker
      assert ch[:risk_officer].approval_blocker
      assert ch[:credit_committee].approval_blocker
      assert ch[:investment_committee].approval_blocker
      assert ch[:ceo].approval_blocker
      assert ch[:institutional_investor].approval_blocker

      # risk_officer fires on the contradiction-score threshold route.
      assert ch[:risk_officer].approval_blocker
      assert result.contradiction_score > 0.3

      # The auditor demands transaction-level evidence regardless of verdict.
      assert ch[:auditor].evidence_requested =~ "transaction-level comparables"
      assert ch[:auditor].evidence_requested =~ "source-independence check"
    end
  end

  describe "challenges_for_assumption/2 — :supported assumption" do
    test "fewer blockers; auditor requests data but does not block when evidence adequate" do
      result = audit(140_000)
      assert result.status == :supported
      # Base fixture: evidence ~0.47 ≥ 0.40 auditor floor.
      assert result.evidence_score >= 0.4

      ch = by_persona(Board.challenges_for_assumption(result, apartment_assumption(140_000)))

      # No status-route or threshold-route blocker fires on a clean :supported.
      refute ch[:cfo].approval_blocker
      refute ch[:risk_officer].approval_blocker
      refute ch[:credit_committee].approval_blocker
      refute ch[:ceo].approval_blocker
      refute ch[:institutional_investor].approval_blocker

      # Auditor still demands transaction data, but it is a :concern, not a block.
      refute ch[:auditor].approval_blocker
      assert ch[:auditor].severity == :concern
      assert ch[:auditor].evidence_requested =~ "transaction-level comparables"

      blockers = Enum.count(Map.values(ch), & &1.approval_blocker)
      assert blockers == 0
    end
  end

  describe "challenges_for_assumption/2 — real Base 140k matrix (board view)" do
    test "prints the full matrix and asserts block vs concern per persona" do
      result = audit(140_000)
      challenges = Board.challenges_for_assumption(result, apartment_assumption(140_000))

      IO.inspect(result,
        label: "AUDIT RESULT — Base apartment 140 000 CZK/m²",
        limit: :infinity,
        printable_limit: :infinity
      )

      IO.inspect(challenges,
        label: "BOARD CHALLENGE MATRIX — Base apartment 140 000 CZK/m²",
        limit: :infinity,
        printable_limit: :infinity
      )

      ch = by_persona(challenges)

      # status :supported, evidence_score ~0.47, contradiction 0.0, risk 0.0:
      # nobody blocks. Several raise concern; institutional_investor is satisfied
      # (inside the consensus band).
      for persona <- Board.personas() do
        refute ch[persona].approval_blocker, "#{persona} unexpectedly blocked"
      end

      # The personas whose concern fires on a clean-but-asking-only :supported.
      assert ch[:auditor].severity == :concern
      assert ch[:pe_partner].severity == :concern

      # The interpolated evidence string carries the REAL evidence score + n.
      n = result.evidence_summary.sample_size
      evidence_str = :erlang.float_to_binary(result.evidence_score, decimals: 2)
      assert ch[:auditor].objection =~ "n=#{n}"
      assert ch[:auditor].objection =~ evidence_str
      assert ch[:auditor].question =~ "n=#{n}"

      # institutional_investor sees the price inside the consensus band.
      assert ch[:institutional_investor].objection =~ "within the consensus band"
    end
  end

  describe "build_matrix/1 + summary/1" do
    test "summary verdict :not_board_ready when a high-impact assumption is blocked" do
      audited = [
        %{assumption: apartment_assumption(200_000), result: audit(200_000)}
      ]

      matrix = Board.build_matrix(audited)
      s = Board.summary(matrix)

      assert s.verdict == :not_board_ready
      assert s.total_blockers > 0
      # pricing is approval-impact 0.9 (high) ⇒ a blocker there sinks readiness.
      assert [ref] = s.blocking_assumptions
      assert ref.category == :pricing
      assert :risk_officer in ref.blocking_personas
    end

    test "summary verdict :board_ready when nothing blocks" do
      audited = [
        %{assumption: apartment_assumption(140_000), result: audit(140_000)}
      ]

      s = Board.summary(Board.build_matrix(audited))

      assert s.verdict == :board_ready
      assert s.total_blockers == 0
      assert s.blocking_assumptions == []
      assert s.total_challenges == 8
    end

    test "F6 — supported pricing + unaudited/unsupported high-impact absorption ⇒ NOT board_ready" do
      # A clean supported pricing assumption AND an absorption assumption that was
      # audited via the fail-closed default path ⇒ :unsupported. Absorption is a
      # high-approval-impact category (0.9), so a board pack that omitted it would
      # read :board_ready by omission. With it in the matrix the verdict must
      # downgrade — to :insufficient (the data-gap verdict), never :board_ready.
      absorption_assumption = %{
        id: "assumption-absorption-base",
        category: :absorption,
        label: "absorption pace",
        value: 8,
        unit: "units/month",
        scenario: :base
      }

      absorption_result =
        Audit.audit_assumption(absorption_assumption, sreality_observations(), sreality_profile())

      assert absorption_result.status == :unsupported
      assert absorption_result.approval_impact_score >= 0.8

      audited = [
        %{assumption: apartment_assumption(140_000), result: audit(140_000)},
        %{assumption: absorption_assumption, result: absorption_result}
      ]

      s = Board.summary(Board.build_matrix(audited))

      refute s.verdict == :board_ready
      assert s.verdict == :insufficient
      assert [ref] = s.unsupported_high_impact
      assert ref.category == :absorption
    end

    test "blockers_by_persona keys every persona" do
      s =
        Board.summary(
          Board.build_matrix([
            %{assumption: apartment_assumption(140_000), result: audit(140_000)}
          ])
        )

      assert Map.keys(s.blockers_by_persona) |> Enum.sort() == Enum.sort(Board.personas())
    end
  end

  describe "anti-hallucination — every figure is from the audit result" do
    test "no fabricated numbers; band, consensus, scores all trace to the result" do
      result = audit(140_000)
      {low, high} = result.achievable_band
      consensus = result.evidence_summary.asking_consensus

      ch = by_persona(Board.challenges_for_assumption(result, apartment_assumption(140_000)))

      low_str = :erlang.float_to_binary(low, decimals: 2)
      high_str = :erlang.float_to_binary(high, decimals: 2)
      consensus_str = :erlang.float_to_binary(consensus, decimals: 2)

      # The CFO question carries the real achievable band + consensus.
      assert ch[:cfo].question =~ low_str
      assert ch[:cfo].question =~ high_str
      assert ch[:cfo].question =~ consensus_str
    end
  end

  describe "determinism" do
    test "identical inputs yield byte-identical matrices" do
      a = Board.challenges_for_assumption(audit(140_000), apartment_assumption(140_000))
      b = Board.challenges_for_assumption(audit(140_000), apartment_assumption(140_000))
      assert a == b
    end

    test "supported and contradicted produce different matrices (logic is live)" do
      supported = Board.challenges_for_assumption(audit(140_000), apartment_assumption(140_000))

      contradicted =
        Board.challenges_for_assumption(audit(200_000), apartment_assumption(200_000))

      refute supported == contradicted
    end
  end
end
