defmodule PrismaticDd.RE.Board do
  @moduledoc """
  Board-intelligence engine — the adversarial committee layer (Phase 9).

  Simulates **eight stakeholder personas** and, for every audited assumption,
  generates the objection each persona would raise in a real investment-committee
  or credit-committee meeting. The output is a **Board Challenge Matrix**:
  one challenge per relevant persona per assumption, plus a board-readiness
  verdict.

  ## Why this exists

  An `%AuditResult{}` (Phase 8) tells you *what the numbers say*. A board does
  not approve numbers — it approves a story told to skeptical, specialised
  stakeholders, each of whom attacks a different flank. This engine pre-stages
  those attacks so the deal team walks in already knowing which committee member
  will block, on what evidence, and why. The point is to fail in the rehearsal,
  not in the room.

  ## The eight persona lenses

  Each persona reads the same `%AuditResult{}` through one fixed lens:

  | persona                  | lens (what it attacks)                                            |
  |--------------------------|-------------------------------------------------------------------|
  | `:ceo`                   | strategic / exit defensibility                                    |
  | `:cfo`                   | price realism + margin impact                                     |
  | `:credit_committee`      | downside, months-of-inventory, debt-service under stress          |
  | `:investment_committee`  | risk-adjusted return, assumption stacking                         |
  | `:pe_partner`            | absorption pace + exit timing                                     |
  | `:institutional_investor`| market-consensus alignment, liquidity                             |
  | `:risk_officer`          | contradiction signals, stress / crisis scenarios                  |
  | `:auditor`               | evidence traceability, source reliability, reproducibility        |

  ## Determinism & anti-hallucination (hard requirement)

  Every challenge is **derived deterministically** from the `%AuditResult{}`.
  The same audit result always yields the same matrix, byte-for-byte. No clock,
  no randomness, no DB in the pure path.

  Challenge text interpolates the **real audit numbers** only — `status`, the
  relevant score, the `achievable_band`, the sample size from
  `evidence_summary`. The engine never invents a figure. `approval_blocker` is
  **rule-derived** (each persona's blocking rule is documented at its builder
  below), never guessed.

  ## Severity & blocking

  `severity ∈ {:info, :concern, :blocker}`. A persona escalates from `:info`
  (no concern) to `:concern` (flagged, not fatal) to `:blocker`
  (`approval_blocker = true`, the persona will not approve as-is). Two routes
  reach `:blocker`:

    1. **Status route (shared):** the assumption status is itself disqualifying
       for that persona's concern — `:contradicted`, `:unsupported`, or `:weak`
       on a category the persona treats as load-bearing.
    2. **Threshold route (persona-specific):** a score crosses that persona's
       documented line (e.g. `risk_officer` blocks if `contradiction_score >
       0.3`; `auditor` blocks if `evidence_score < 0.4`). See each builder.

  ## Pure vs. orchestration

  - `challenges_for_assumption/2` / `build_matrix/1` / `summary/1` — pure. No
    I/O. Independently testable. This is the board's actual logic.
  - `run_for_version/1` — orchestration. Loads audited assumptions, re-runs the
    audit, generates challenges, persists `re_board_challenges`. All DB work is
    isolated here so the pure core stays deterministic and DB-free.
  """

  alias PrismaticDd.RE.Audit
  alias PrismaticDd.RE.Audit.AuditResult
  alias PrismaticDd.RE.Schemas.BoardChallenge
  alias PrismaticDd.RE.Schemas.SourceProfile

  require Logger

  # --- Documented thresholds -------------------------------------------------

  # A persona blocks on the *status route* when the assumption status is in this
  # set for a category the persona treats as load-bearing. These three statuses
  # mean the BP value is not defensibly evidenced (`:weak`/`:unsupported`) or is
  # actively refuted by the market (`:contradicted`).
  @blocking_statuses [:weak, :unsupported, :contradicted]

  # risk_officer threshold route: any contradiction signal above this fraction of
  # full conflict is a board-stop. 0.3 ⇒ the value overshoots the achievable
  # ceiling by ≳ 7.5 % (contradiction_score = overshoot / 0.25), which a risk
  # function treats as a stress-scenario failure, not noise.
  @risk_officer_contradiction_block 0.3

  # auditor threshold route: evidence below this cannot be relied upon for a
  # board paper. 0.4 corresponds to roughly a thin or low-reliability sample —
  # below the line where a reliability-weighted median is defensible.
  @auditor_evidence_block 0.4

  # credit_committee threshold route: downside capital risk above this is a
  # debt-service concern that blocks. risk_score is already scaled by category
  # approval impact, so 0.4 is a material overshoot on a high-impact category.
  @credit_risk_block 0.4

  # investment_committee threshold route: risk-adjusted return is unacceptable
  # when downside risk is high AND confidence is low. Documented at its builder.
  @ic_risk_block 0.4
  @ic_confidence_floor 0.4

  # institutional_investor threshold route: consensus-alignment requires a
  # derived achievable band; absent a band (no usable market evidence) liquidity
  # cannot be judged and the position is un-investable for a passive allocator.

  # The approval-impact weight above which a single persona blocker is enough to
  # sink board-readiness for the whole assumption (pricing/absorption = 0.9).
  @high_approval_impact 0.8

  # All eight personas, in board-paper order.
  @personas [
    :ceo,
    :cfo,
    :credit_committee,
    :investment_committee,
    :pe_partner,
    :institutional_investor,
    :risk_officer,
    :auditor
  ]

  defmodule Challenge do
    @moduledoc """
    A single persona's adversarial challenge to one assumption.

    Pure-core value object (not an Ecto schema). Carries the `persona`, the
    `question` it would ask the deal team, the `objection` it raises, the
    `evidence_requested` to satisfy it, whether it is an `approval_blocker`, and
    the derived `severity`. All text is interpolated from real audit numbers.
    """

    @type severity :: :info | :concern | :blocker

    @type t :: %__MODULE__{
            persona: atom(),
            question: String.t(),
            objection: String.t(),
            evidence_requested: String.t(),
            approval_blocker: boolean(),
            severity: severity()
          }

    @enforce_keys [
      :persona,
      :question,
      :objection,
      :evidence_requested,
      :approval_blocker,
      :severity
    ]
    defstruct [:persona, :question, :objection, :evidence_requested, :approval_blocker, :severity]
  end

  @typedoc "An assumption paired with its audit result — the unit the matrix is built from."
  @type audited :: %{
          required(:assumption) => map(),
          required(:result) => AuditResult.t()
        }

  # ===========================================================================
  # Pure core
  # ===========================================================================

  @doc """
  Returns the list of valid personas in board-paper order.
  """
  @spec personas() :: [atom()]
  def personas, do: @personas

  @doc """
  Generates one challenge per persona (8) for a single assumption. Pure.

  Same `%AuditResult{}` + assumption ⇒ same list of `%Challenge{}`, always. No
  I/O. Every challenge's text and `approval_blocker` is derived from the audit
  numbers — nothing is invented.

  ## Arguments

    * `result` — the `%AuditResult{}` from `PrismaticDd.RE.Audit.audit_assumption/3`.
    * `assumption` — the assumption struct/map (provides `:category`, `:label`,
      `:value`, `:unit` for human-readable interpolation; never a source of
      verdict logic).
  """
  @spec challenges_for_assumption(AuditResult.t(), map()) :: [Challenge.t()]
  def challenges_for_assumption(%AuditResult{} = result, assumption) do
    ctx = context(result, assumption)
    Enum.map(@personas, fn persona -> build(persona, result, ctx) end)
  end

  @doc """
  Builds the full Board Challenge Matrix across many audited assumptions. Pure.

  ## Arguments

    * `audited` — a list of `%{assumption: map(), result: %AuditResult{}}`.

  Returns a list of `%{assumption: map(), result: %AuditResult{}, challenges:
  [%Challenge{}]}` — the assumption × persona grid a board reviews.
  """
  @spec build_matrix([audited()]) :: [map()]
  def build_matrix(audited) when is_list(audited) do
    Enum.map(audited, fn %{assumption: assumption, result: %AuditResult{} = result} ->
      %{
        assumption: assumption,
        result: result,
        challenges: challenges_for_assumption(result, assumption)
      }
    end)
  end

  @doc """
  Summarises a matrix: blocker counts per persona + board-readiness verdict. Pure.

  ## Verdict rule (documented — F6: no board-ready by omission)

  The verdict distinguishes three failure modes so a board can tell a *data gap*
  from a *refuted assumption*:

    * **`:insufficient`** — a high-approval-impact assumption
      (`approval_impact_score >= #{@high_approval_impact}`, i.e. pricing /
      absorption — the GDV/decision drivers) is **`:unsupported`** (or
      `:not_audited`, see below). The category was never adequately evidenced, so
      the board cannot even assess it. This is the fail-closed verdict that
      prevents "board-ready by omission": a whole category silently missing from
      the matrix, or present but unevidenced, must NOT read as approvable.

    * **`:not_board_ready`** — a high-impact assumption was audited and carries a
      blocker on an *adversarial* basis (`:contradicted`/`:weak` or a
      threshold-route block). The market actively refutes it or the evidence is
      too thin; a committee member will refuse to sign.

    * **`:conditional`** — blockers exist but only on lower-impact assumptions;
      approvable subject to clearing those objections.

    * **`:board_ready`** — no blockers at all.

  Precedence: `:insufficient` > `:not_board_ready` > `:conditional` >
  `:board_ready`. A high-impact `:unsupported` assumption is strictly worse than a
  high-impact `:contradicted` one for *readiness signalling*: contradiction means
  "we looked and it failed"; unsupported means "we never had the evidence to
  look", which a board must not mistake for a clean pass.

  Returns a map: `:blockers_by_persona`, `:total_blockers`, `:total_challenges`,
  `:blocking_assumptions`, `:unsupported_high_impact`, and `:verdict`.
  """
  @spec summary([map()]) :: map()
  def summary(matrix) when is_list(matrix) do
    all_challenges = Enum.flat_map(matrix, & &1.challenges)

    blockers_by_persona =
      @personas
      |> Map.new(fn p -> {p, 0} end)
      |> then(fn acc ->
        all_challenges
        |> Enum.filter(& &1.approval_blocker)
        |> Enum.reduce(acc, fn ch, acc ->
          Map.update!(acc, ch.persona, &(&1 + 1))
        end)
      end)

    blocking_assumptions =
      Enum.filter(matrix, fn row ->
        Enum.any?(row.challenges, & &1.approval_blocker)
      end)

    high_impact_blocked? =
      Enum.any?(blocking_assumptions, fn row ->
        row.result.approval_impact_score >= @high_approval_impact
      end)

    # A high-impact assumption whose status is :unsupported (never adequately
    # evidenced / not wired) — the "board-ready by omission" failure mode (F6).
    unsupported_high_impact =
      Enum.filter(matrix, fn row ->
        row.result.approval_impact_score >= @high_approval_impact and
          row.result.status == :unsupported
      end)

    verdict =
      cond do
        unsupported_high_impact != [] -> :insufficient
        high_impact_blocked? -> :not_board_ready
        blocking_assumptions != [] -> :conditional
        true -> :board_ready
      end

    %{
      blockers_by_persona: blockers_by_persona,
      total_blockers: Enum.count(all_challenges, & &1.approval_blocker),
      total_challenges: length(all_challenges),
      blocking_assumptions: Enum.map(blocking_assumptions, &assumption_ref/1),
      unsupported_high_impact: Enum.map(unsupported_high_impact, &assumption_ref/1),
      verdict: verdict
    }
  end

  # ===========================================================================
  # Per-persona challenge builders — each documents its own blocking rule
  # ===========================================================================

  # Shared interpolation context. Every figure here comes from the audit result
  # or the assumption — never fabricated.
  defp context(%AuditResult{} = result, assumption) do
    summary = result.evidence_summary || %{}

    %{
      label: to_string(fetch(assumption, :label) || fetch(assumption, :category) || "assumption"),
      category: fetch(assumption, :category),
      unit: to_string(fetch(assumption, :unit) || ""),
      value: fmt(result_value(result, assumption)),
      status: result.status,
      status_str: status_str(result.status),
      n: Map.get(summary, :sample_size, 0),
      consensus: Map.get(summary, :asking_consensus),
      band: result.achievable_band,
      evidence: pct(result.evidence_score),
      contradiction: pct(result.contradiction_score),
      confidence: pct(result.confidence_score),
      risk: pct(result.risk_score),
      uncertainty: pct(result.uncertainty_score),
      approval_impact: result.approval_impact_score
    }
  end

  # --- CEO — strategic / exit defensibility ----------------------------------
  #
  # BLOCKING RULE: blocks when the assumption status is :contradicted (the story
  # told to an acquirer at exit would be refuted by the market) OR when status is
  # :unsupported on a high-approval-impact category (cannot defend a deal-driving
  # assumption with no evidence). :weak alone is a concern, not a CEO block — the
  # CEO delegates evidence depth to the auditor/IC.
  defp build(:ceo, %AuditResult{} = result, c) do
    blocker =
      result.status == :contradicted or
        (result.status == :unsupported and high_impact?(result))

    severity = severity(blocker, result.status in [:weak, :unsupported])

    question =
      "Can we defend the #{c.label} assumption (#{c.value} #{c.unit}) to an acquirer at exit, " <>
        "given the audit returned status #{c.status_str} with approval-impact #{pct(c.approval_impact)}?"

    objection = ceo_objection(result.status, c)

    evidence =
      "A one-page exit-defensibility note tying #{c.label} to the equity story, with the audit " <>
        "status (#{c.status_str}) and the achievable band #{band_str(c.band, c.unit)} stated explicitly."

    challenge(:ceo, question, objection, evidence, blocker, severity)
  end

  # --- CFO — price realism + margin impact -----------------------------------
  #
  # BLOCKING RULE: blocks when status ∈ {:contradicted, :unsupported} (the price
  # is either refuted or unevidenced, so the margin build is unreliable) OR when
  # contradiction_score > 0 on a pricing category (any overshoot of the
  # achievable ceiling directly erodes modelled margin). :weak ⇒ concern.
  defp build(:cfo, %AuditResult{} = result, c) do
    blocker =
      result.status in [:contradicted, :unsupported] or
        (result.contradiction_score > 0.0 and c.category == :pricing)

    severity = severity(blocker, result.status == :weak)

    question =
      "Is #{c.value} #{c.unit} a *realised* price, not an asking price? The achievable band is " <>
        "#{band_str(c.band, c.unit)} (asking consensus #{fmt(c.consensus)}); where does #{c.value} sit, and what does that do to gross margin?"

    objection = cfo_objection(result, c)

    evidence =
      "A margin bridge at the achievable-band low #{band_low_str(c.band, c.unit)} vs the BP value " <>
        "#{c.value} #{c.unit}, plus the realisation-factor assumption that maps asking to achievable."

    challenge(:cfo, question, objection, evidence, blocker, severity)
  end

  # --- Credit committee — downside, inventory, debt-service under stress ------
  #
  # BLOCKING RULE: blocks when status ∈ {:contradicted, :unsupported, :weak}
  # (cannot underwrite debt against an unevidenced/refuted revenue line) OR when
  # risk_score > #{@credit_risk_block} (modelled downside capital-at-risk is
  # large enough to threaten debt-service coverage under stress).
  defp build(:credit_committee, %AuditResult{} = result, c) do
    blocker =
      result.status in @blocking_statuses or
        result.risk_score > @credit_risk_block

    severity = severity(blocker, result.risk_score > 0.0 or result.uncertainty_score > 0.5)

    question =
      "Under a stress case, how many months of inventory does #{c.label} imply and does debt-service " <>
        "coverage hold? Downside risk_score is #{c.risk}, uncertainty #{c.uncertainty}, status #{c.status_str}."

    objection = credit_objection(result, c)

    evidence =
      "A downside cash-flow with sell-down at the achievable-band low #{band_low_str(c.band, c.unit)}, " <>
        "a months-of-inventory schedule, and a DSCR sensitivity at status #{c.status_str}."

    challenge(:credit_committee, question, objection, evidence, blocker, severity)
  end

  # --- Investment committee — risk-adjusted return, assumption stacking -------
  #
  # BLOCKING RULE: blocks when status ∈ {:contradicted, :unsupported} OR when
  # downside risk_score > #{@ic_risk_block} AND confidence_score <
  # #{@ic_confidence_floor} (high risk with low confidence = an unacceptable
  # risk-adjusted return). The IC also flags assumption-stacking as a concern
  # whenever uncertainty is elevated.
  defp build(:investment_committee, %AuditResult{} = result, c) do
    blocker =
      result.status in [:contradicted, :unsupported] or
        (result.risk_score > @ic_risk_block and result.confidence_score < @ic_confidence_floor)

    severity = severity(blocker, result.uncertainty_score > 0.4 or result.status == :weak)

    question =
      "Does #{c.label} clear our risk-adjusted return hurdle once stacked with the other assumptions? " <>
        "confidence #{c.confidence}, risk #{c.risk}, uncertainty #{c.uncertainty}, status #{c.status_str}."

    objection = ic_objection(result, c)

    evidence =
      "A risk-adjusted IRR with #{c.label} flexed across the achievable band #{band_str(c.band, c.unit)}, " <>
        "and a tornado showing how this assumption stacks with absorption and timing."

    challenge(:investment_committee, question, objection, evidence, blocker, severity)
  end

  # --- PE partner — absorption pace + exit timing -----------------------------
  #
  # BLOCKING RULE: blocks when status ∈ {:contradicted, :unsupported} (no
  # defensible basis for the absorption/exit-timing model that the return rests
  # on) OR when this is a high-approval-impact assumption whose status is :weak
  # (a thinly-evidenced deal-driver puts the exit-timing thesis at risk). Pure
  # pricing with adequate evidence is a concern about *pace*, not a block.
  defp build(:pe_partner, %AuditResult{} = result, c) do
    blocker =
      result.status in [:contradicted, :unsupported] or
        (result.status == :weak and high_impact?(result))

    severity = severity(blocker, true)

    question =
      "At #{c.value} #{c.unit}, what absorption pace does #{c.label} require to hit the exit window, and " <>
        "is that pace supported (status #{c.status_str}, uncertainty #{c.uncertainty})?"

    objection = pe_objection(result, c)

    evidence =
      "An absorption schedule pricing units at the achievable band #{band_str(c.band, c.unit)}, with " <>
        "an exit-timing sensitivity and the months-on-market the #{c.label} price implies."

    challenge(:pe_partner, question, objection, evidence, blocker, severity)
  end

  # --- Institutional investor — market-consensus alignment, liquidity ---------
  #
  # BLOCKING RULE: blocks when there is no achievable band (no usable market
  # evidence ⇒ status :unsupported ⇒ band nil — a passive allocator cannot judge
  # liquidity without a market reference) OR when status is :contradicted (the
  # position is off-consensus and therefore illiquid at the modelled price).
  # Being *inside* the consensus band is exactly what this persona wants.
  defp build(:institutional_investor, %AuditResult{} = result, c) do
    blocker =
      is_nil(result.achievable_band) or result.status == :contradicted

    severity = severity(blocker, result.status in [:weak] or result.uncertainty_score > 0.4)

    question =
      "Is #{c.value} #{c.unit} aligned with market consensus (band #{band_str(c.band, c.unit)}, " <>
        "consensus #{fmt(c.consensus)}, n=#{c.n}), and is the position liquid at that price?"

    objection = institutional_objection(result, c)

    evidence =
      "A consensus-alignment chart placing #{c.value} #{c.unit} within the achievable band " <>
        "#{band_str(c.band, c.unit)}, plus a liquidity/time-on-market read from the n=#{c.n} sample."

    challenge(:institutional_investor, question, objection, evidence, blocker, severity)
  end

  # --- Risk officer — contradiction signals, stress / crisis scenarios --------
  #
  # BLOCKING RULE: blocks when contradiction_score > #{@risk_officer_contradiction_block}
  # (a material contradiction signal is a stress-scenario failure) OR when status
  # is :contradicted/:unsupported. Elevated uncertainty without contradiction is
  # a documented concern, not a block.
  defp build(:risk_officer, %AuditResult{} = result, c) do
    blocker =
      result.contradiction_score > @risk_officer_contradiction_block or
        result.status in [:contradicted, :unsupported]

    severity =
      severity(blocker, result.uncertainty_score > 0.4 or result.contradiction_score > 0.0)

    question =
      "What is the crisis-scenario outcome for #{c.label} if the market moves against us? " <>
        "contradiction signal #{c.contradiction}, uncertainty #{c.uncertainty}, status #{c.status_str}."

    objection = risk_objection(result, c)

    evidence =
      "A stress matrix for #{c.label} (base / downside / crisis) showing the loss if the price falls to " <>
        "the achievable-band low #{band_low_str(c.band, c.unit)}, and the contradiction signal's source."

    challenge(:risk_officer, question, objection, evidence, blocker, severity)
  end

  # --- Auditor — evidence traceability, source reliability, reproducibility ---
  #
  # BLOCKING RULE: blocks when evidence_score < #{@auditor_evidence_block} (the
  # evidence base is too thin/low-reliability/narrow to rely on for a board
  # paper) OR when status is :unsupported (nothing to trace). The auditor ALWAYS
  # demands transaction-level evidence and a source-independence check — but that
  # demand is a :concern when evidence is adequate, a :blocker when it is not.
  defp build(:auditor, %AuditResult{} = result, c) do
    blocker =
      result.evidence_score < @auditor_evidence_block or result.status == :unsupported

    severity = severity(blocker, true)

    question =
      "Can the #{c.label} verdict (#{c.status_str}) be reproduced from source? Evidence score is " <>
        "#{c.evidence} on n=#{c.n} #{evidence_kind(c)} observations."

    objection = auditor_objection(result, c)

    evidence =
      "Evidence score is #{c.evidence} on n=#{c.n} #{evidence_kind(c)} observations; provide " <>
        "transaction-level comparables and a source-independence check before this can be relied upon."

    challenge(:auditor, question, objection, evidence, blocker, severity)
  end

  # ===========================================================================
  # Objection text (status-/score-aware, interpolating real numbers only)
  # ===========================================================================

  defp ceo_objection(:contradicted, c),
    do:
      "The market refutes #{c.value} #{c.unit} (status :contradicted, contradiction #{c.contradiction}). " <>
        "I will not stand behind a deal-driving price an acquirer can immediately disprove."

  defp ceo_objection(:unsupported, c),
    do:
      "#{c.label} carries no usable evidence (status :unsupported) yet sits at approval-impact " <>
        "#{pct(c.approval_impact)}. We are asking the board to bet the exit on an unevidenced number."

  defp ceo_objection(:weak, c),
    do:
      "#{c.label} is only weakly supported (#{c.value} #{c.unit}); the exit story is exposed if it slips. " <>
        "Acceptable to present, but flag it as a watch-item."

  defp ceo_objection(_status, c),
    do:
      "#{c.label} (#{c.value} #{c.unit}) is defensible at status #{c.status_str}; the exit story holds. " <>
        "No strategic objection."

  defp cfo_objection(%AuditResult{contradiction_score: cs} = result, c) when cs > 0.0,
    do:
      "#{c.value} #{c.unit} overshoots the achievable ceiling (#{band_high_str(c.band, c.unit)}); " <>
        "contradiction #{c.contradiction}, status #{status_str(result.status)}. Every CZK over the band is margin we will not realise."

  defp cfo_objection(%AuditResult{status: :unsupported}, c),
    do:
      "I cannot build a margin off an unevidenced price (#{c.label}, status :unsupported). The asking-vs-achievable gap is unknown, so the margin is unknown."

  defp cfo_objection(_result, c),
    do:
      "#{c.value} #{c.unit} sits inside the achievable band #{band_str(c.band, c.unit)}; the margin build holds " <>
        "if the realisation factor is right. Show me the asking→achievable mapping."

  defp credit_objection(%AuditResult{status: status}, c)
       when status in [:contradicted, :unsupported, :weak],
       do:
         "I will not underwrite debt against a #{status_str(status)} revenue line (#{c.label}). " <>
           "risk_score #{c.risk}, uncertainty #{c.uncertainty} — debt-service coverage is not demonstrable under stress."

  defp credit_objection(%AuditResult{risk_score: rs}, c) when rs > @credit_risk_block,
    do:
      "Downside risk_score #{c.risk} on #{c.label} implies a sell-down shortfall that threatens DSCR. " <>
        "Show months-of-inventory under stress before any facility."

  defp credit_objection(_result, c),
    do:
      "#{c.label} clears the downside test (risk #{c.risk}); debt-service holds. " <>
        "Still want a months-of-inventory schedule at the band low #{band_low_str(c.band, c.unit)}."

  defp ic_objection(%AuditResult{status: status} = _r, c)
       when status in [:contradicted, :unsupported],
       do:
         "Risk-adjusted return is not assessable at status #{status_str(status)} (#{c.label}). " <>
           "We are stacking a #{status_str(status)} assumption under the IRR — that is not investable."

  defp ic_objection(%AuditResult{risk_score: rs, confidence_score: cf}, c)
       when rs > @ic_risk_block and cf < @ic_confidence_floor,
       do:
         "High downside (risk #{c.risk}) with low confidence (#{c.confidence}) on #{c.label} fails the " <>
           "risk-adjusted hurdle. The return does not compensate for the uncertainty."

  defp ic_objection(_result, c),
    do:
      "#{c.label} is acceptable risk-adjusted (risk #{c.risk}, confidence #{c.confidence}), but verify " <>
        "the assumption stack — uncertainty is #{c.uncertainty} and these correlate on the downside."

  defp pe_objection(%AuditResult{status: status} = _r, c)
       when status in [:contradicted, :unsupported],
       do:
         "No defensible absorption basis at status #{status_str(status)} (#{c.label}); the exit-timing " <>
           "thesis collapses if units do not move at #{c.value} #{c.unit}."

  defp pe_objection(_result, c),
    do:
      "At #{c.value} #{c.unit}, absorption pace drives the exit. Status #{c.status_str}, uncertainty #{c.uncertainty}: " <>
        "show the months-on-market and whether the exit window survives a slower sell-down."

  defp institutional_objection(%AuditResult{achievable_band: nil}, c),
    do:
      "No market consensus band could be derived for #{c.label} (status #{c.status_str}). " <>
        "Without a consensus reference I cannot judge liquidity — un-investable for a passive mandate."

  defp institutional_objection(%AuditResult{status: :contradicted}, c),
    do:
      "#{c.value} #{c.unit} is off-consensus (above the band #{band_str(c.band, c.unit)}, contradiction #{c.contradiction}). " <>
        "Off-consensus pricing is illiquid at the modelled price."

  defp institutional_objection(_result, c),
    do:
      "#{c.value} #{c.unit} is within the consensus band #{band_str(c.band, c.unit)} (n=#{c.n}). " <>
        "Consensus-aligned; confirm liquidity with a time-on-market read."

  defp risk_objection(%AuditResult{contradiction_score: cs}, c)
       when cs > @risk_officer_contradiction_block,
       do:
         "Contradiction signal #{c.contradiction} on #{c.label} is a stress-scenario failure, not noise. " <>
           "Under a downside move this position breaks; I am blocking pending a crisis-case."

  defp risk_objection(%AuditResult{status: status}, c)
       when status in [:contradicted, :unsupported],
       do:
         "Status #{status_str(status)} on #{c.label} leaves no stress envelope to test. " <>
           "uncertainty #{c.uncertainty} — I cannot bound the crisis outcome."

  defp risk_objection(_result, c),
    do:
      "No material contradiction on #{c.label} (signal #{c.contradiction}), but uncertainty is #{c.uncertainty}. " <>
        "I want the crisis scenario at the band low #{band_low_str(c.band, c.unit)} for completeness."

  defp auditor_objection(%AuditResult{status: :unsupported}, c),
    do:
      "Nothing to trace: #{c.label} is :unsupported, evidence #{c.evidence}, n=#{c.n}. " <>
        "No source, no reproducibility — this cannot appear in a board paper as a fact."

  defp auditor_objection(%AuditResult{evidence_score: es}, c) when es < @auditor_evidence_block,
    do:
      "Evidence #{c.evidence} on n=#{c.n} #{evidence_kind(c)} observations is below the reliance threshold. " <>
        "Asking-only data is not a transaction record; the verdict is not yet reproducible."

  defp auditor_objection(_result, c),
    do:
      "Evidence #{c.evidence} on n=#{c.n} #{evidence_kind(c)} observations is adequate to rely on, but it is " <>
        "asking-only. I still require transaction-level comparables and a source-independence check."

  # ===========================================================================
  # Orchestration (DB) — isolated from the pure path
  # ===========================================================================

  @doc """
  Generates and persists board challenges for every audited assumption in a version.

  Impure orchestration. It:

    1. Loads assumptions via `PrismaticDd.RE.list_assumptions/1`. **Fail-closed**:
       an empty assumption set returns `{:error, :no_assumptions}`.
    2. Loads observations and source profiles, and re-runs the pure
       `PrismaticDd.RE.Audit.audit_assumption/3` for each assumption so the
       challenges rest on a fresh, deterministic audit result.
    3. Builds the matrix via the pure `build_matrix/1`.
    4. Persists each `%Challenge{}` as a `re_board_challenges` row (linked to its
       assumption) via the configured repo. Rows that fail their changeset are
       skipped and logged, never forced.

  Returns `{:ok, %{matrix: matrix, summary: summary, persisted: count}}` or
  `{:error, reason}`. The pure path is unaffected by any DB failure here.

  ## Options

    * `:persist` (default `true`) — when `false`, builds the matrix without
      writing any rows (useful for previewing a board pack).
  """
  @spec run_for_version(Ecto.UUID.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_for_version(business_plan_version_id, opts \\ [])
      when is_binary(business_plan_version_id) do
    persist? = Keyword.get(opts, :persist, true)

    case PrismaticDd.RE.list_assumptions(business_plan_version_id) do
      [] ->
        {:error, :no_assumptions}

      assumptions ->
        observations = PrismaticDd.RE.list_market_observations()
        profiles = load_source_profiles()

        audited =
          Enum.map(assumptions, fn assumption ->
            %{
              assumption: assumption,
              result: Audit.audit_assumption(assumption, observations, profiles)
            }
          end)

        matrix = build_matrix(audited)

        persisted = if persist?, do: persist_matrix(matrix), else: 0

        {:ok, %{matrix: matrix, summary: summary(matrix), persisted: persisted}}
    end
  end

  defp load_source_profiles do
    PrismaticDd.RE.repo().all(SourceProfile)
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError] ->
      Logger.warning("[Board] could not load source profiles: #{inspect(e)}")
      []
  end

  # Persist one re_board_challenges row per challenge. Each row links to its
  # assumption. Changeset failures are skipped + logged (fail-closed), never
  # forced. Returns the number of rows successfully written.
  defp persist_matrix(matrix) do
    repo = PrismaticDd.RE.repo()

    Enum.reduce(matrix, 0, fn row, acc ->
      assumption_id = fetch(row.assumption, :id)

      Enum.reduce(row.challenges, acc, fn challenge, acc2 ->
        attrs = %{
          assumption_id: assumption_id,
          persona: challenge.persona,
          question: challenge.question,
          objection: challenge.objection,
          evidence_requested: challenge.evidence_requested,
          approval_blocker: challenge.approval_blocker
        }

        case persist_challenge(repo, attrs) do
          :ok -> acc2 + 1
          :error -> acc2
        end
      end)
    end)
  end

  defp persist_challenge(repo, attrs) do
    %BoardChallenge{}
    |> BoardChallenge.changeset(attrs)
    |> repo.insert()
    |> case do
      {:ok, _row} ->
        :ok

      {:error, changeset} ->
        Logger.warning("[Board] skipped challenge (changeset): #{inspect(changeset.errors)}")
        :error
    end
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError] ->
      Logger.warning("[Board] could not persist challenge: #{inspect(e)}")
      :error
  end

  # ===========================================================================
  # Small helpers
  # ===========================================================================

  defp challenge(persona, question, objection, evidence, blocker, severity) do
    %Challenge{
      persona: persona,
      question: question,
      objection: objection,
      evidence_requested: evidence,
      approval_blocker: blocker,
      severity: severity
    }
  end

  # Severity from the blocking decision + a "concern?" predicate. A blocker is
  # always :blocker; otherwise :concern when flagged, else :info. Single source
  # of truth so severity and approval_blocker can never disagree.
  defp severity(true, _concern?), do: :blocker
  defp severity(false, true), do: :concern
  defp severity(false, false), do: :info

  defp high_impact?(%AuditResult{approval_impact_score: s}), do: s >= @high_approval_impact

  # Asking-only vs other evidence kind, read from the assumption category — no
  # fabrication, just a label for the demanded evidence.
  defp evidence_kind(%{category: :pricing}), do: "asking-only"
  defp evidence_kind(_c), do: "market"

  defp result_value(%AuditResult{evidence_summary: %{value: v}}, _assumption) when is_number(v),
    do: v

  defp result_value(_result, assumption), do: to_number(fetch(assumption, :value))

  defp status_str(status), do: ":" <> to_string(status)

  defp assumption_ref(row) do
    %{
      id: fetch(row.assumption, :id),
      label: fetch(row.assumption, :label),
      category: fetch(row.assumption, :category),
      status: row.result.status,
      approval_impact_score: row.result.approval_impact_score,
      blocking_personas:
        row.challenges |> Enum.filter(& &1.approval_blocker) |> Enum.map(& &1.persona)
    }
  end

  # --- formatting ------------------------------------------------------------

  defp band_str(nil, _unit), do: "[no band — no usable market evidence]"

  defp band_str({low, high}, unit), do: "[#{fmt(low)}, #{fmt(high)}] #{unit}" |> String.trim()

  defp band_low_str(nil, _unit), do: "[no band]"
  defp band_low_str({low, _high}, unit), do: "#{fmt(low)} #{unit}" |> String.trim()

  defp band_high_str(nil, _unit), do: "[no band]"
  defp band_high_str({_low, high}, unit), do: "#{fmt(high)} #{unit}" |> String.trim()

  # Format a score in [0,1] as a 2-decimal string (e.g. 0.47). Anti-hallucination:
  # this is the *real* audit score, only re-rendered, never re-derived.
  defp pct(n) when is_number(n), do: :erlang.float_to_binary(n * 1.0, decimals: 2)
  defp pct(_), do: "n/a"

  defp fmt(nil), do: "n/a"
  defp fmt(n) when is_float(n), do: :erlang.float_to_binary(n, decimals: 2)
  defp fmt(n) when is_integer(n), do: Integer.to_string(n)
  defp fmt(%Decimal{} = d), do: Decimal.to_string(d)
  defp fmt(n), do: to_string(n)

  defp to_number(nil), do: nil
  defp to_number(%Decimal{} = d), do: Decimal.to_float(d)
  defp to_number(n) when is_number(n), do: n
  defp to_number(_), do: nil

  defp fetch(%{__struct__: _} = struct, key), do: Map.get(struct, key)

  defp fetch(map, key) when is_map(map), do: Map.get(map, key) || Map.get(map, to_string(key))

  defp fetch(_other, _key), do: nil
end
