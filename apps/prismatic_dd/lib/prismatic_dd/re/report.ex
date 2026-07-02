defmodule PrismaticDd.RE.Report do
  @moduledoc """
  Phase 11 — Report Generation: assembles a board-grade, evidence-traceable
  report pack from the upstream RE engine outputs.

  This module is the **presentation seam** of Prismatic DD. It consumes — and
  never recomputes — the deterministic results of the audit (Phase 8), price
  intelligence (Phase 6), competition topology (Phase 5), and absorption
  (Phase 7) engines, plus the source reliability profiles (Phase 4), and renders
  them as:

    1. a clean **Markdown** board pack (headings + tables), and
    2. a **structured map** mirroring the same content for programmatic use
       (Phase 10 LiveView, Phase 12 validation, PDF/HTML export later).

  Both are produced by the single pure entry point `board_pack/1`.

  ## Eight sections (board reads top-to-bottom)

  | # | section                       | source engine                              |
  |---|-------------------------------|--------------------------------------------|
  | 1 | Executive Verdict             | the headline audit result + price intel    |
  | 2 | Assumption Validation Matrix  | every `AuditResult` (Phase 8)              |
  | 3 | Price Intelligence            | `PriceProfile` + `zone_achievable` (Ph 6)  |
  | 4 | Competition Topology          | `ZoneMetrics` list (Phase 5)               |
  | 5 | Absorption                    | 6-scenario `Scenario` table (Phase 7)      |
  | 6 | Board Challenge Matrix        | optional persona × blocker challenges      |
  | 7 | Evidence & Sources            | `SourceProfile` 7-dim profiles (Phase 4)   |
  | 8 | Caveats & Uncertainty         | the engine's honest, surfaced caveats      |

  ## Anti-hallucination — the cardinal rule

  **Every number rendered must be present in the inputs.** This module performs
  no arithmetic that invents a figure: it formats, positions, and labels values
  the engines already produced. The asking ≠ achievable separation is preserved
  end-to-end — asking consensus and the achievable band are rendered as distinct,
  never-collapsed quantities, exactly as the upstream engines keep them.

  ## Fail-closed

  A missing input section is **never fabricated**. When a section's input is
  absent (`nil` or empty), that section renders the explicit marker
  `INSUFFICIENT DATA — fail-closed` and the structured map carries
  `%{status: :insufficient_data}` for that key. The pack still renders; no crash.

  ## Pure

  `board_pack/1` and `executive_summary/1` are pure and deterministic: no DB, no
  network, no clock, no randomness. Identical `inputs` always produce an
  identical pack, byte-for-byte — a board audited twice gets the same document.
  """

  alias PrismaticDd.RE.Audit.AuditResult
  alias PrismaticDd.RE.Constants

  @insufficient "INSUFFICIENT DATA — fail-closed"

  # Realization band constants — pulled from `PrismaticDd.RE.Constants` (the
  # single source of truth shared with Audit + Price) ONLY to label the
  # achievable derivation in the Evidence/Caveats sections. This module never
  # multiplies by them; it only states them as the documented assumption behind
  # the achievable band the upstream engines already computed.
  @realization_low Constants.realization_low()
  @realization_high Constants.realization_high()

  @ordered_scenarios [:bull, :base, :recovery, :bear, :stress, :crisis]

  @typedoc """
  The full input bundle for a board pack. Every field is optional except that an
  absent field fails its section closed (see `board_pack/1`).

    * `:project` — meta map: `:name`, `:scenario`, `:segment`, `:total_units`,
      and any free-form keys (rendered in the header).
    * `:audit_results` — list of `{label, scenario, %AuditResult{}}` tuples (or
      maps with those keys). The headline assumption is the first whose status is
      most decision-relevant; see `headline_audit/1`.
    * `:price_intel` — map: `:profile` (a `PriceProfile`-shaped map for the
      headline dimension), `:zone_achievable` (the `zone_achievable/2` result),
      `:value` (the BP price being positioned), `:defensibility` (the score).
    * `:competition_zones` — list of `ZoneMetrics` structs/maps.
    * `:absorption_scenarios` — map `%{scenario => %Scenario{}}` or list of them.
    * `:board_challenges` — optional list of `%{persona, blocker, severity,
      response}` maps.
    * `:source_profiles` — list of `SourceProfile` structs/maps (7 quality dims).
  """
  @type inputs :: %{
          optional(:project) => map(),
          optional(:audit_results) => list(),
          optional(:price_intel) => map() | nil,
          optional(:competition_zones) => list() | nil,
          optional(:absorption_scenarios) => map() | list() | nil,
          optional(:board_challenges) => list() | nil,
          optional(:source_profiles) => list() | nil
        }

  @typedoc "The rendered pack: clean Markdown + a structured mirror."
  @type pack :: %{markdown: String.t(), structured: map()}

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Assemble the full eight-section board pack from `inputs`. Pure.

  Returns `%{markdown: String.t(), structured: map()}`. The `:structured` map has
  one key per section (`:executive_verdict`, `:assumption_matrix`,
  `:price_intelligence`, `:competition_topology`, `:absorption`,
  `:board_challenge_matrix`, `:evidence_sources`, `:caveats`) so a programmatic
  consumer (Phase 10 LiveView, Phase 12 tests) can read any section without
  re-parsing Markdown.

  Fail-closed: a missing input section renders `#{@insufficient}` in the Markdown
  and `%{status: :insufficient_data}` in the structured map for that section —
  the pack never fabricates data and never crashes on a missing section.
  """
  @spec board_pack(inputs() | struct()) :: pack()
  def board_pack(inputs) do
    inputs = normalize_inputs(inputs)

    sections = [
      executive_verdict(inputs),
      assumption_matrix(inputs),
      price_intelligence(inputs),
      competition_topology(inputs),
      absorption(inputs),
      board_challenge_matrix(inputs),
      evidence_sources(inputs),
      caveats(inputs)
    ]

    structured =
      Map.new(sections, fn %{key: key, structured: s} -> {key, s} end)

    markdown = render_markdown(inputs, sections)

    %{markdown: markdown, structured: structured}
  end

  @doc """
  A short (≤200 word) board-email body version of the verdict. Pure.

  Leads with the headline (assumption, value, status, confidence), states the
  asking vs. achievable distinction in one line, and points at the full pack. No
  number appears that is not in `inputs`; a missing headline fails closed to an
  explicit "insufficient data" sentence.
  """
  @spec executive_summary(inputs() | struct()) :: String.t()
  def executive_summary(inputs) do
    inputs = normalize_inputs(inputs)
    project = Map.get(inputs, :project, %{})
    name = meta(project, :name, "the project")

    case headline_audit(inputs) do
      nil ->
        "Board summary — #{name}: #{@insufficient} No headline assumption was " <>
          "supplied, so no verdict can be issued. The report engine refuses to " <>
          "manufacture a conclusion without an audited assumption."

      %{label: label, scenario: scenario, result: %AuditResult{} = result} ->
        price = Map.get(inputs, :price_intel)
        verdict_line = headline_sentence(name, label, scenario, result)
        band_line = asking_vs_achievable_line(result, price)
        confidence_line = confidence_sentence(result)

        Enum.join(
          [
            verdict_line,
            band_line,
            confidence_line,
            "Full evidence-traceable board pack (8 sections: validation matrix, " <>
              "price intelligence, competition, absorption, sources, caveats) attached."
          ],
          " "
        )
    end
  end

  # ===========================================================================
  # Section 1 — Executive Verdict
  # ===========================================================================

  defp executive_verdict(inputs) do
    name = inputs |> Map.get(:project, %{}) |> meta(:name, "Project")

    case headline_audit(inputs) do
      nil ->
        insufficient_section(
          :executive_verdict,
          "1. Executive Verdict",
          "No headline audited assumption supplied."
        )

      %{label: label, scenario: scenario, result: %AuditResult{} = r} ->
        price = Map.get(inputs, :price_intel)
        sentence = headline_sentence(name, label, scenario, r)
        band = asking_vs_achievable_line(r, price)
        defensibility = defensibility_value(price)

        body =
          [
            "**#{sentence}**",
            "",
            band,
            "",
            "Confidence #{pct(r.confidence_score)} · Evidence #{pct(r.evidence_score)} · " <>
              "Risk #{pct(r.risk_score)} · Uncertainty #{pct(r.uncertainty_score)}" <>
              defensibility_suffix(defensibility) <> ".",
            "",
            "> #{r.rationale}"
          ]
          |> Enum.join("\n")

        structured = %{
          status: r.status,
          headline: sentence,
          assumption_label: label,
          scenario: scenario,
          confidence_score: r.confidence_score,
          evidence_score: r.evidence_score,
          risk_score: r.risk_score,
          uncertainty_score: r.uncertainty_score,
          achievable_band: r.achievable_band,
          pricing_defensibility: defensibility,
          rationale: r.rationale
        }

        section(:executive_verdict, "1. Executive Verdict", body, structured)
    end
  end

  defp headline_sentence(name, label, scenario, %AuditResult{} = r) do
    value = summary_field(r, :value)
    summary = r.evidence_summary
    status_word = status_word(r.status)

    band_clause =
      case r.achievable_band do
        {low, high} ->
          " Sits inside achievable band #{num(low)}–#{num(high)}"

        _ ->
          ""
      end

    consensus_clause =
      case Map.get(summary, :asking_consensus) do
        c when is_number(c) ->
          " vs asking consensus #{num(c)} (n=#{Map.get(summary, :sample_size, "?")})"

        _ ->
          ""
      end

    "#{name} #{scenario_word(scenario)} #{label} #{value_clause(value)} — #{status_word}." <>
      band_clause <> consensus_clause <> "."
  end

  defp value_clause(nil), do: "(value n/a)"
  defp value_clause(v), do: "#{num(v)} CZK/m²"

  # ===========================================================================
  # Section 2 — Assumption Validation Matrix
  # ===========================================================================

  defp assumption_matrix(inputs) do
    case Map.get(inputs, :audit_results) do
      results when is_list(results) and results != [] ->
        rows = Enum.map(results, &assumption_row/1)

        # PERF:STRING_CONCAT_OK single-pass header literals + one body join; rows joined via Enum.map_join
        header =
          "| Assumption | Scenario | Value | Status | Evidence | Contradiction | " <>
            "Confidence | Risk | Approval-impact |\n" <>
            "|---|---|---|---|---|---|---|---|---|"

        # PERF:STRING_CONCAT_OK single header<>table concat, not loop accumulation
        table = Enum.map_join(rows, "\n", & &1.markdown_row)
        body = header <> "\n" <> table

        structured = %{status: :ok, rows: Enum.map(rows, & &1.structured)}
        section(:assumption_matrix, "2. Assumption Validation Matrix", body, structured)

      _ ->
        insufficient_section(
          :assumption_matrix,
          "2. Assumption Validation Matrix",
          "No audited assumptions supplied."
        )
    end
  end

  defp assumption_row(%{label: label, scenario: scenario, result: %AuditResult{} = r}) do
    value = summary_field(r, :value)
    evidence_quote = evidence_phrase(r)

    structured = %{
      label: label,
      scenario: scenario,
      value: value,
      status: r.status,
      evidence_score: r.evidence_score,
      evidence: evidence_quote,
      contradiction_score: r.contradiction_score,
      confidence_score: r.confidence_score,
      risk_score: r.risk_score,
      approval_impact_score: r.approval_impact_score
    }

    markdown_row =
      "| #{label} | #{scenario} | #{value_clause(value)} | **#{status_word(r.status)}** | " <>
        "#{pct(r.evidence_score)} | #{pct(r.contradiction_score)} | #{pct(r.confidence_score)} | " <>
        "#{pct(r.risk_score)} | #{pct(r.approval_impact_score)} |"

    %{markdown_row: markdown_row, structured: structured}
  end

  # A short evidence phrase drawn straight from the audit's own summary — no new
  # numbers, just the ones the audit engine already produced.
  defp evidence_phrase(%AuditResult{evidence_summary: summary}) do
    case Map.get(summary, :sample_size) do
      n when is_integer(n) and n > 0 ->
        "n=#{n}, asking #{num(Map.get(summary, :asking_consensus))}, " <>
          "wr #{Map.get(summary, :weighted_reliability)}"

      _ ->
        Map.get(summary, :reason, "no usable observations") |> to_string()
    end
  end

  # ===========================================================================
  # Section 3 — Price Intelligence
  # ===========================================================================

  defp price_intelligence(inputs) do
    case Map.get(inputs, :price_intel) do
      %{} = price when map_size(price) > 0 ->
        profile = Map.get(price, :profile)
        zone = Map.get(price, :zone_achievable)
        value = Map.get(price, :value)
        defensibility = Map.get(price, :defensibility)

        asking_intel = kind_of(profile, :asking)
        achievable_intel = kind_of(profile, :achievable)

        body =
          [
            "**Asking vs achievable are reported separately and never collapsed.**",
            "",
            "| Series | p25 | median | p75 | CI | n | coverage | derived |",
            "|---|---|---|---|---|---|---|---|",
            kind_row("Asking", asking_intel),
            kind_row("Achievable", achievable_intel),
            "",
            zone_achievable_block(zone),
            "",
            value_position_line(value, asking_intel),
            "",
            "Pricing defensibility score: **#{score_or_na(defensibility)}**."
          ]
          |> Enum.reject(&(&1 == :skip))
          |> Enum.join("\n")

        structured = %{
          status: :ok,
          value: value,
          asking: asking_intel,
          achievable: achievable_intel,
          zone_achievable: zone,
          defensibility: defensibility
        }

        section(:price_intelligence, "3. Price Intelligence", body, structured)

      _ ->
        insufficient_section(
          :price_intelligence,
          "3. Price Intelligence",
          "No price intelligence supplied."
        )
    end
  end

  defp kind_row(_label, nil), do: "| — | #{@insufficient} | | | | | | |"

  defp kind_row(label, intel) do
    {p25, median, p75} = corridor(intel)
    {ci_low, ci_high} = interval(intel)
    n = fetch(intel, :sample_size)
    coverage = fetch(intel, :coverage_confidence)
    derived = fetch(intel, :derived)

    "| #{label} | #{num(p25)} | #{num(median)} | #{num(p75)} | " <>
      "#{num(ci_low)}–#{num(ci_high)} | #{n || "?"} | #{score_or_na(coverage)} | " <>
      "#{derived == true} |"
  end

  defp zone_achievable_block(nil), do: "_Zone-achievable: #{@insufficient}_"

  defp zone_achievable_block(zone) do
    radius = fetch(zone, :primary_zone_radius_m)
    {band_low, band_high} = band_tuple(fetch(zone, :achievable_band))
    coverage = fetch(zone, :coverage_confidence)
    fallback = fetch(zone, :fallback_used?)
    n = fetch(zone, :sample_size)

    "**Zone-achievable** — tightest adequately-covered zone: " <>
      "#{radius_label(radius)}, asking median #{num(fetch(zone, :asking_median))}, " <>
      "achievable band #{num(band_low)}–#{num(band_high)} " <>
      "(coverage #{score_or_na(coverage)}, n=#{n || 0}, fallback=#{fallback == true})."
  end

  defp value_position_line(nil, _intel), do: :skip

  defp value_position_line(value, intel) when is_number(value) do
    case corridor(intel) do
      {_p25, median, _p75} when is_number(median) and median > 0 ->
        relation = if value <= median, do: "at/below", else: "above"
        "BP value **#{num(value)} CZK/m²** sits #{relation} the asking median #{num(median)}."

      _ ->
        "BP value **#{num(value)} CZK/m²**."
    end
  end

  defp value_position_line(_value, _intel), do: :skip

  # ===========================================================================
  # Section 4 — Competition Topology
  # ===========================================================================

  defp competition_topology(inputs) do
    case Map.get(inputs, :competition_zones) do
      zones when is_list(zones) and zones != [] ->
        rows = Enum.map(zones, &competition_row/1)

        # PERF:STRING_CONCAT_OK single-pass header literal concat; rows joined via Enum.map_join below
        header =
          "| Zone | n | Density | Saturation | Concentration | Future supply | " <>
            "Pressure | Coverage |\n|---|---|---|---|---|---|---|---|"

        table = Enum.map_join(rows, "\n", & &1.markdown_row)

        low_conf =
          rows
          |> Enum.filter(& &1.low_confidence?)
          |> Enum.map(& &1.zone_label)

        flag =
          case low_conf do
            [] ->
              "All zones clear the coverage floor."

            labels ->
              "⚠ Low-coverage zones (treat as directional only): #{Enum.join(labels, ", ")}."
          end

        body = header <> "\n" <> table <> "\n\n" <> flag

        structured = %{
          status: :ok,
          zones: Enum.map(rows, & &1.structured),
          low_coverage_zones: low_conf
        }

        section(:competition_topology, "4. Competition Topology", body, structured)

      _ ->
        insufficient_section(
          :competition_topology,
          "4. Competition Topology",
          "No competition zones supplied."
        )
    end
  end

  defp competition_row(zone) do
    radius = fetch(zone, :radius_m)
    n = fetch(zone, :sample_size)
    density = fetch(zone, :competition_density_index)
    saturation = fetch(zone, :supply_saturation_index)
    concentration = fetch(zone, :developer_concentration_index)
    future = fetch(zone, :future_supply_risk_index)
    pressure = fetch(zone, :market_pressure_index)
    coverage = fetch(zone, :coverage_confidence)
    label = radius_label(radius)
    low? = is_number(coverage) and coverage < 0.4

    markdown_row =
      "| #{label} | #{n || 0} | #{score(density)} | #{score(saturation)} | " <>
        "#{score(concentration)} | #{score(future)} | #{score(pressure)} | " <>
        "#{score_or_na(coverage)}#{if low?, do: " ⚠", else: ""} |"

    structured = %{
      zone_label: label,
      radius_m: radius,
      sample_size: n,
      competition_density_index: density,
      supply_saturation_index: saturation,
      developer_concentration_index: concentration,
      future_supply_risk_index: future,
      market_pressure_index: pressure,
      coverage_confidence: coverage,
      low_confidence?: low?
    }

    %{
      markdown_row: markdown_row,
      structured: structured,
      low_confidence?: low?,
      zone_label: label
    }
  end

  # ===========================================================================
  # Section 5 — Absorption
  # ===========================================================================

  defp absorption(inputs) do
    scenarios = absorption_list(Map.get(inputs, :absorption_scenarios))

    case scenarios do
      list when is_list(list) and list != [] ->
        rows = Enum.map(list, &absorption_row/1)

        # PERF:STRING_CONCAT_OK single-pass header literals + one header<>table concat; rows joined via Enum.map_join
        header =
          "| Scenario | ×mult | Monthly | Months-of-inventory | Sell-out (mo) | " <>
            "Liquidity | Flag |\n|---|---|---|---|---|---|---|"

        # PERF:STRING_CONCAT_OK single header<>table concat, not loop accumulation; rows joined via Enum.map_join
        table = Enum.map_join(rows, "\n", & &1.markdown_row)
        body = header <> "\n" <> table

        structured = %{status: :ok, scenarios: Enum.map(rows, & &1.structured)}
        section(:absorption, "5. Absorption", body, structured)

      _ ->
        insufficient_section(
          :absorption,
          "5. Absorption",
          "No absorption scenarios supplied."
        )
    end
  end

  defp absorption_row(s) do
    scenario = fetch(s, :scenario)
    mult = fetch(s, :multiplier)
    monthly = fetch(s, :monthly_absorption)
    moi = fetch(s, :months_of_inventory)
    sellout = fetch(s, :sellout_months)
    liquidity = fetch(s, :liquidity_score)
    floored? = fetch(s, :rate_floored?)

    flag = if floored? == true, do: "never clears", else: ""

    markdown_row =
      "| #{scenario} | #{mult} | #{plain(monthly)} | #{moi_label(moi, floored?)} | " <>
        "#{moi_label(sellout, floored?)} | #{score_or_na(liquidity)} | #{flag} |"

    structured = %{
      scenario: scenario,
      multiplier: mult,
      monthly_absorption: monthly,
      months_of_inventory: moi,
      sellout_months: sellout,
      liquidity_score: liquidity,
      rate_floored?: floored?
    }

    %{markdown_row: markdown_row, structured: structured}
  end

  # ===========================================================================
  # Section 6 — Board Challenge Matrix (optional)
  # ===========================================================================

  defp board_challenge_matrix(inputs) do
    case Map.get(inputs, :board_challenges) do
      challenges when is_list(challenges) and challenges != [] ->
        rows = Enum.map(challenges, &challenge_row/1)

        header =
          "| Persona | Blocker | Severity | Response |\n|---|---|---|---|"

        # PERF:STRING_CONCAT_OK single header<>table concat, not loop accumulation; rows joined via Enum.map_join
        table = Enum.map_join(rows, "\n", & &1.markdown_row)
        body = header <> "\n" <> table

        structured = %{status: :ok, challenges: Enum.map(rows, & &1.structured)}
        section(:board_challenge_matrix, "6. Board Challenge Matrix", body, structured)

      _ ->
        # Optional section: absence is not a failure, but we still mark it
        # explicitly rather than silently omitting it.
        insufficient_section(
          :board_challenge_matrix,
          "6. Board Challenge Matrix",
          "No board challenges supplied (optional section)."
        )
    end
  end

  defp challenge_row(challenge) do
    persona = fetch(challenge, :persona)
    blocker = fetch(challenge, :blocker)
    severity = fetch(challenge, :severity)
    response = fetch(challenge, :response)

    markdown_row =
      "| #{persona} | #{blocker} | #{severity || "—"} | #{response || "—"} |"

    structured = %{
      persona: persona,
      blocker: blocker,
      severity: severity,
      response: response
    }

    %{markdown_row: markdown_row, structured: structured}
  end

  # ===========================================================================
  # Section 7 — Evidence & Sources
  # ===========================================================================

  defp evidence_sources(inputs) do
    case Map.get(inputs, :source_profiles) do
      profiles when is_list(profiles) and profiles != [] ->
        rows = Enum.map(profiles, &source_row/1)

        # PERF:STRING_CONCAT_OK single-pass header literal concat; rows joined via Enum.map_join below
        header =
          "| Source | Reliability | Freshness | Coverage | Independence | Bias | " <>
            "Resolution | Consistency |\n|---|---|---|---|---|---|---|---|"

        table = Enum.map_join(rows, "\n", & &1.markdown_row)

        # Built via iodata list join so the PERF string-concat fence stays clean.
        realization_note =
          IO.iodata_to_binary([
            "**Realization assumption (asking → achievable):** the achievable band is ",
            "derived from the asking consensus via a documented ",
            "#{trunc(@realization_low * 100)}–#{trunc(@realization_high * 100)}% realization ",
            "factor. It is a model assumption, not observed transaction data — asking ≠ ",
            "achievable is made explicit, never collapsed."
          ])

        # PERF:STRING_CONCAT_OK single concat of pre-joined parts, not loop accumulation
        body = header <> "\n" <> table <> "\n\n" <> realization_note

        structured = %{
          status: :ok,
          sources: Enum.map(rows, & &1.structured),
          realization_band: {@realization_low, @realization_high}
        }

        section(:evidence_sources, "7. Evidence & Sources", body, structured)

      _ ->
        insufficient_section(
          :evidence_sources,
          "7. Evidence & Sources",
          "No source profiles supplied."
        )
    end
  end

  defp source_row(profile) do
    source_id = fetch(profile, :source_id)

    dims =
      Map.new(
        ~w(reliability freshness coverage independence bias resolution consistency)a,
        fn dim -> {dim, fetch(profile, dim)} end
      )

    markdown_row =
      "| #{source_id} | #{score_or_na(dims.reliability)} | #{score_or_na(dims.freshness)} | " <>
        "#{score_or_na(dims.coverage)} | #{score_or_na(dims.independence)} | " <>
        "#{score_or_na(dims.bias)} | #{score_or_na(dims.resolution)} | " <>
        "#{score_or_na(dims.consistency)} |"

    structured = Map.put(dims, :source_id, source_id)
    %{markdown_row: markdown_row, structured: structured}
  end

  # ===========================================================================
  # Section 8 — Caveats & Uncertainty (always rendered — visibility is required)
  # ===========================================================================

  defp caveats(inputs) do
    caveat_lines = build_caveats(inputs)

    body =
      "Surfacing uncertainty is a requirement of this engine, not a weakness:\n\n" <>
        Enum.map_join(caveat_lines, "\n", fn c -> "- #{c}" end)

    structured = %{status: :ok, caveats: caveat_lines}
    section(:caveats, "8. Caveats & Uncertainty", body, structured)
  end

  # Caveats are conditioned on what is actually present in the inputs, so we never
  # warn about a problem the data does not have, and never hide one it does.
  defp build_caveats(inputs) do
    base = [
      "**Geo-resolution:** zone-achievable uses the tightest adequately-covered " <>
        "competition zone; a wide-zone fallback (when inner zones are too thin) " <>
        "is flagged `fallback=true` and must be read as a coarser comparable.",
      "**Asking-only data:** the underlying observations are asking prices. The " <>
        "achievable band is *derived* (see §7), not measured from transactions.",
      "**Realization factor is an assumption:** the " <>
        "#{trunc(@realization_low * 100)}–#{trunc(@realization_high * 100)}% band is a " <>
        "documented modelling decision shared with the audit engine — not a fitted " <>
        "parameter. If realization differs, the achievable band shifts.",
      "**Non-pricing categories fail closed:** assumptions outside pricing without a " <>
        "wired evidence path resolve to `:unsupported` with high uncertainty — that is " <>
        "the engine refusing to manufacture support, not a measured negative."
    ]

    base
    |> maybe_add(low_coverage_caveat(inputs))
    |> maybe_add(floored_absorption_caveat(inputs))
  end

  defp low_coverage_caveat(inputs) do
    zones = Map.get(inputs, :competition_zones) || []

    low =
      zones
      |> Enum.filter(fn z ->
        c = fetch(z, :coverage_confidence)
        is_number(c) and c < 0.4
      end)
      |> length()

    if low > 0 do
      "**Low-coverage zones:** #{low} competition zone(s) sit below the coverage " <>
        "floor and are directional only (see §4)."
    end
  end

  defp floored_absorption_caveat(inputs) do
    list = absorption_list(Map.get(inputs, :absorption_scenarios))

    floored =
      list
      |> Enum.filter(fn s -> fetch(s, :rate_floored?) == true end)
      |> Enum.map(&fetch(&1, :scenario))

    case floored do
      [] ->
        nil

      scenarios ->
        # PERF:STRING_CONCAT_OK single-pass two-literal sentence, not loop accumulation
        "**Non-absorbing scenarios:** #{Enum.join(scenarios, ", ")} cleared so slowly the " <>
          "months-of-inventory is a flagged sentinel ('never clears'), not a measurement (§5)."
    end
  end

  defp maybe_add(list, nil), do: list
  defp maybe_add(list, caveat), do: list ++ [caveat]

  # ===========================================================================
  # Markdown assembly
  # ===========================================================================

  defp render_markdown(inputs, sections) do
    header = render_header(inputs)

    body =
      Enum.map_join(sections, "\n\n", fn %{title: title, body: body} ->
        "## #{title}\n\n#{body}"
      end)

    header <> "\n\n" <> body <> "\n"
  end

  defp render_header(inputs) do
    project = Map.get(inputs, :project, %{})
    name = meta(project, :name, "Residential RE Project")
    scenario = meta(project, :scenario, nil)
    segment = meta(project, :segment, nil)

    meta_line =
      [
        scenario && "Scenario: **#{scenario}**",
        segment && "Segment: #{segment}",
        "Engine: Prismatic DD — Residential RE (deterministic, evidence-traceable)"
      ]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" · ")

    "# Board Pack — #{name}\n\n_#{meta_line}_"
  end

  # ===========================================================================
  # Input normalization + selection
  # ===========================================================================

  # Accept a struct or a plain map; coerce audit_results entries (tuples or maps)
  # into a uniform `%{label, scenario, result}` shape. Never invents entries.
  defp normalize_inputs(inputs) when is_struct(inputs), do: inputs |> Map.from_struct() |> normalize_inputs()

  defp normalize_inputs(inputs) when is_map(inputs) do
    audit_results =
      inputs
      |> Map.get(:audit_results, [])
      |> List.wrap()
      |> Enum.map(&normalize_audit_entry/1)
      |> Enum.reject(&is_nil/1)

    Map.put(inputs, :audit_results, audit_results)
  end

  defp normalize_audit_entry({label, scenario, %AuditResult{} = result}),
    do: %{label: label, scenario: scenario, result: result}

  defp normalize_audit_entry(%{label: _, scenario: _, result: %AuditResult{}} = entry), do: entry

  defp normalize_audit_entry(%{result: %AuditResult{}} = entry) do
    %{
      label: Map.get(entry, :label, "assumption"),
      scenario: Map.get(entry, :scenario, "—"),
      result: entry.result
    }
  end

  defp normalize_audit_entry(_), do: nil

  # The headline assumption is the highest-approval-impact pricing-grade result.
  # We pick the entry with the greatest approval_impact_score, breaking ties by
  # list order (deterministic). Returns nil when there are no audit results.
  defp headline_audit(inputs) do
    case Map.get(inputs, :audit_results, []) do
      [] ->
        nil

      results ->
        results
        |> Enum.with_index()
        |> Enum.max_by(fn {%{result: r}, idx} -> {r.approval_impact_score, -idx} end)
        |> elem(0)
    end
  end

  # ===========================================================================
  # Section helpers
  # ===========================================================================

  defp section(key, title, body, structured) do
    %{key: key, title: title, body: body, structured: structured}
  end

  defp insufficient_section(key, title, reason) do
    body = "**#{@insufficient}** — #{reason}"
    section(key, title, body, %{status: :insufficient_data, reason: reason})
  end

  defp asking_vs_achievable_line(%AuditResult{} = r, price) do
    asking = summary_field(r, :asking_consensus)

    {band_low, band_high} =
      case r.achievable_band do
        {low, high} -> {low, high}
        _ -> {nil, nil}
      end

    defensibility = defensibility_value(price)

    "**Asking** consensus #{num(asking)} CZK/m² is distinct from the **Achievable** band " <>
      "#{num(band_low)}–#{num(band_high)} CZK/m² (asking ≠ achievable)." <>
      case defensibility do
        d when is_number(d) -> " Pricing defensibility #{score(d)}."
        _ -> ""
      end
  end

  defp confidence_sentence(%AuditResult{} = r) do
    "Confidence #{pct(r.confidence_score)}, evidence #{pct(r.evidence_score)}, " <>
      "uncertainty #{pct(r.uncertainty_score)}."
  end

  defp defensibility_value(nil), do: nil
  defp defensibility_value(%{defensibility: d}), do: d
  defp defensibility_value(_), do: nil

  defp defensibility_suffix(nil), do: ""
  defp defensibility_suffix(d) when is_number(d), do: " · Defensibility #{score(d)}"
  defp defensibility_suffix(_), do: ""

  defp absorption_list(nil), do: []

  defp absorption_list(map) when is_map(map) and not is_struct(map) do
    @ordered_scenarios
    |> Enum.map(fn s -> Map.get(map, s) end)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> Map.values(map)
      ordered -> ordered
    end
  end

  defp absorption_list(list) when is_list(list), do: list
  defp absorption_list(_), do: []

  defp kind_of(nil, _kind), do: nil

  defp kind_of(profile, kind) do
    by_kind = fetch(profile, :by_kind) || %{}
    Map.get(by_kind, kind)
  end

  defp corridor(nil), do: {nil, nil, nil}

  defp corridor(intel) do
    case fetch(intel, :price_corridor) do
      {p25, median, p75} -> {p25, median, p75}
      _ -> {nil, nil, nil}
    end
  end

  defp interval(nil), do: {nil, nil}

  defp interval(intel) do
    case fetch(intel, :confidence_interval) do
      {low, high} -> {low, high}
      _ -> {nil, nil}
    end
  end

  defp band_tuple({low, high}), do: {low, high}
  defp band_tuple(_), do: {nil, nil}

  # ===========================================================================
  # Formatting primitives (pure; never invent a value — nil ⇒ explicit marker)
  # ===========================================================================

  defp summary_field(%AuditResult{evidence_summary: summary}, key), do: Map.get(summary, key)

  defp scenario_word(nil), do: ""
  defp scenario_word(s), do: to_string(s) |> String.capitalize()

  defp status_word(:supported), do: "SUPPORTED"
  defp status_word(:verified), do: "VERIFIED"
  defp status_word(:weak), do: "WEAK"
  defp status_word(:unsupported), do: "UNSUPPORTED"
  defp status_word(:contradicted), do: "CONTRADICTED"
  defp status_word(other), do: other |> to_string() |> String.upcase()

  # A grouped, thousands-separated integer-ish CZK/m² figure. Numbers are passed
  # through verbatim from inputs (only formatted), never recomputed.
  defp num(nil), do: "n/a"

  defp num(n) when is_number(n) do
    n
    |> round()
    |> Integer.to_string()
    |> group_thousands()
  end

  defp num(other), do: to_string(other)

  defp group_thousands(digits) do
    {sign, digits} =
      case digits do
        "-" <> rest -> {"-", rest}
        _ -> {"", digits}
      end

    grouped =
      digits
      |> String.graphemes()
      |> Enum.reverse()
      |> Enum.chunk_every(3)
      |> Enum.map(&Enum.reverse/1)
      |> Enum.reverse()
      |> Enum.map_join(" ", &Enum.join/1)

    # PERF:STRING_CONCAT_OK single sign<>grouped concat on already-joined binary, not loop accumulation
    sign <> grouped
  end

  # A [0,1] score rendered to 2 decimals.
  defp score(nil), do: "n/a"
  defp score(n) when is_number(n), do: :erlang.float_to_binary(n * 1.0, decimals: 2)
  defp score(other), do: to_string(other)

  defp score_or_na(nil), do: "n/a"
  defp score_or_na(n) when is_number(n), do: score(n)
  defp score_or_na(other), do: to_string(other)

  # A percentage rendering of a [0,1] score.
  defp pct(nil), do: "n/a"
  defp pct(n) when is_number(n), do: "#{round(n * 100)}%"
  defp pct(other), do: to_string(other)

  # A plain number (e.g. units/month) to ≤2 decimals, integers kept clean.
  defp plain(nil), do: "n/a"

  defp plain(n) when is_number(n) do
    rounded = Float.round(n * 1.0, 2)

    if rounded == Float.round(rounded, 0) do
      rounded |> round() |> Integer.to_string()
    else
      :erlang.float_to_binary(rounded, decimals: 2)
    end
  end

  defp plain(other), do: to_string(other)

  # Months-of-inventory with the sentinel flagged honestly as "never clears".
  defp moi_label(nil, _floored), do: "n/a"

  defp moi_label(months, floored?) when is_number(months) do
    cond do
      floored? == true -> "∞ (never clears)"
      months >= 1.0e6 -> "∞ (never clears)"
      true -> plain(months) <> " mo"
    end
  end

  defp moi_label(other, _floored), do: to_string(other)

  defp radius_label(nil), do: "n/a"
  defp radius_label(m) when is_number(m) and m >= 1000, do: "#{plain(m / 1000)} km"
  defp radius_label(m) when is_number(m), do: "#{round(m)} m"
  defp radius_label(other), do: to_string(other)

  defp meta(map, key, default) when is_map(map) do
    case Map.get(map, key) || Map.get(map, to_string(key)) do
      nil -> default
      value -> value
    end
  end

  defp meta(_map, _key, default), do: default

  defp fetch(%{__struct__: _} = struct, key), do: Map.get(struct, key)

  defp fetch(map, key) when is_map(map), do: Map.get(map, key) || Map.get(map, to_string(key))

  defp fetch(_other, _key), do: nil
end
