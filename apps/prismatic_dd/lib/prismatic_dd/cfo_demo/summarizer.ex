defmodule PrismaticDd.CfoDemo.Summarizer do
  @moduledoc """
  Pure functions that turn a `PrismaticDd.QuickInvestigate` envelope into
  CFO-readable narrative blocks.

  No I/O, no network calls, no LLM. Deterministic templating only —
  this keeps the demo auditable and testable.
  """

  @type envelope :: map()

  @type summary :: %{
          executive_summary: String.t(),
          cfo_recommendation: String.t(),
          cfo_severity_level: String.t(),
          board_verdict: String.t(),
          overall_score: float() | nil,
          confidence: float() | nil,
          top_findings: [map()],
          what_is_unknown: [String.t()],
          recommended_next_action: String.t(),
          capability_trace: [map()]
        }

  @doc """
  Build the full CFO-readable summary from a pipeline envelope.

  Accepts both atom-keyed and string-keyed maps. Returns string fields
  even when the input is sparse — no nil leaks into the UI.
  """
  @spec summarize(envelope(), keyword()) :: summary()
  def summarize(envelope, opts \\ []) do
    company_name = Keyword.get(opts, :company_name, "the subject")
    domain = Keyword.get(opts, :domain)

    verdict = pick_verdict(envelope)
    board = board_verdict(verdict)
    severity = severity_for_verdict(verdict)
    score = pick_score(envelope)
    confidence = pick_confidence(envelope)
    findings = top_findings(envelope)
    unknown = what_is_unknown(envelope)
    capability = capability_trace(envelope)

    %{
      executive_summary: build_executive_summary(company_name, domain, board, score, confidence, findings),
      cfo_recommendation: build_recommendation(board, severity, findings),
      cfo_severity_level: severity,
      board_verdict: board,
      overall_score: score,
      confidence: confidence,
      top_findings: findings,
      what_is_unknown: unknown,
      recommended_next_action: recommended_action(board),
      capability_trace: capability
    }
  end

  @doc """
  Maps an envelope verdict to a board-readable outcome.

  Returns one of: `"Proceed"`, `"Proceed with conditions"`,
  `"Pause"`, `"Reject"`. Unknown verdicts default to `"Pause"` —
  ambiguity should never look like green-light.
  """
  @spec board_verdict(atom() | String.t() | nil) :: String.t()
  def board_verdict(verdict) do
    case to_string_safe(verdict) do
      "proceed" -> "Proceed"
      "accept" -> "Proceed"
      "proceed_with_conditions" -> "Proceed with conditions"
      "review" -> "Proceed with conditions"
      "caution" -> "Pause"
      "risk" -> "Reject"
      "halt" -> "Reject"
      _ -> "Pause"
    end
  end

  @doc "Maps an envelope verdict (atom/string) to a CFO severity level."
  @spec severity_for_verdict(atom() | String.t() | nil) :: String.t()
  def severity_for_verdict(verdict) do
    case to_string_safe(verdict) do
      "proceed" -> "informational"
      "accept" -> "informational"
      "proceed_with_conditions" -> "watch"
      "review" -> "watch"
      "caution" -> "actionable"
      "risk" -> "urgent"
      "halt" -> "critical"
      _ -> "watch"
    end
  end

  defp pick_verdict(envelope) do
    cond do
      v = get_in_either(envelope, [:recommendation, :verdict]) -> v
      v = get_in_either(envelope, [:verdict]) -> v
      true -> :unknown
    end
  end

  defp pick_score(envelope) do
    cond do
      v = get_in_either(envelope, [:scorecard, :total_score]) -> to_float(v)
      v = get_in_either(envelope, [:scorecard, :overall_score]) -> to_float(v)
      v = get_in_either(envelope, [:risk_score]) -> to_float(v)
      true -> nil
    end
  end

  defp pick_confidence(envelope) do
    cond do
      v = get_in_either(envelope, [:scorecard, :confidence]) -> to_float(v)
      v = get_in_either(envelope, [:confidence]) -> to_float(v)
      true -> nil
    end
  end

  defp build_executive_summary(company, domain, board, score, confidence, findings) do
    score_part =
      if is_number(score),
        do: "risk score #{Float.round(score / 1.0, 1)}/100",
        else: "risk score not yet quantified"

    confidence_part =
      if is_number(confidence),
        do: "confidence #{trunc(Float.round(confidence * 100, 0))}%",
        else: "confidence not assessed"

    domain_part = if domain && domain != "", do: " · #{domain}", else: ""

    finding_part =
      case findings do
        [] ->
          "No material findings surfaced from the sources we could query."

        [first | _] ->
          title = Map.get(first, :title) || Map.get(first, "title") || "unspecified driver"
          "Lead driver: #{title}."
      end

    """
    #{company}#{domain_part}: #{score_part}; #{confidence_part}. Board outcome: #{board}. #{finding_part}
    """
    |> String.trim()
  end

  defp build_recommendation(board, severity, findings) do
    finding_count = length(findings)

    base =
      case board do
        "Proceed" ->
          "Proceed. Evidence does not support holding the decision."

        "Proceed with conditions" ->
          "Proceed with conditions. Each condition must have a named owner and a due date before sign-off."

        "Pause" ->
          "Pause. Resolve the open concerns before any new commitment or capital is released."

        "Reject" ->
          "Reject. Material risk indicators outweigh the upside; document the rationale and stand down."

        _ ->
          "Pause. Insufficient evidence for a green-light decision; expand source coverage first."
      end

    "#{base} (severity #{severity}; #{finding_count} finding(s) reviewed.)"
  end

  defp recommended_action(board) do
    case board do
      "Proceed" ->
        "Log the assessment in the quarterly risk register and revisit in 90 days."

      "Proceed with conditions" ->
        "Capture each condition as a tracked obligation with named owner and due date; review at next milestone."

      "Pause" ->
        "Halt new commitments. Request remediation evidence from the counterparty within 10 working days."

      "Reject" ->
        "Stand down the deal. Brief the risk committee, prepare a deal-break memo, and queue an alternative shortlist."

      _ ->
        "Expand source coverage and re-run the assessment before any capital decision."
    end
  end

  defp top_findings(envelope) do
    raw =
      get_in_either(envelope, [:scorecard, :top_drivers]) ||
        get_in_either(envelope, [:reasons]) ||
        get_in_either(envelope, [:findings]) ||
        []

    raw
    |> Enum.take(5)
    |> Enum.map(&normalize_finding/1)
  end

  defp normalize_finding(%{} = finding) do
    %{
      title: pick_string(finding, [:title, "title", :name, "name"], "Unspecified finding"),
      category: pick_string(finding, [:category, "category"], "general"),
      severity: pick_string(finding, [:risk_level, "risk_level", :severity, "severity"], "medium"),
      confidence: to_float(pick_first(finding, [:confidence, "confidence", :reliability, "reliability"])),
      summary: pick_string(finding, [:snippet, "snippet", :description, "description", :reason, "reason"], "")
    }
  end

  defp normalize_finding(other) do
    %{title: inspect(other), category: "general", severity: "medium", confidence: nil, summary: ""}
  end

  defp what_is_unknown(envelope) do
    missing =
      get_in_either(envelope, [:scorecard, :missing_evidence]) ||
        get_in_either(envelope, [:uncertainty, :missing_dimensions]) ||
        []

    explicit =
      get_in_either(envelope, [:uncertainty, :open_questions]) ||
        get_in_either(envelope, [:counter_evidence]) ||
        []

    domain_gaps = domain_evidence_gaps(envelope)

    (Enum.map(missing, &humanize_missing/1) ++
       Enum.map(explicit, &humanize_unknown/1) ++ domain_gaps)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
    |> Enum.take(8)
  end

  defp domain_evidence_gaps(envelope) do
    case get_in_either(envelope, [:domain_evidence]) do
      %{perimeter_enrichment_available: false} = ev ->
        [
          "Perimeter / external attack-surface enrichment is unavailable for #{Map.get(ev, :normalized_domain) || "this domain"}; only the user-provided input was recorded."
        ]

      %{"perimeter_enrichment_available" => false} = ev ->
        [
          "Perimeter / external attack-surface enrichment is unavailable for #{Map.get(ev, "normalized_domain") || "this domain"}; only the user-provided input was recorded."
        ]

      _ ->
        []
    end
  end

  defp humanize_missing(category) when is_atom(category), do: humanize_missing(Atom.to_string(category))

  defp humanize_missing(category) when is_binary(category) do
    "No evidence collected in category: #{String.replace(category, "_", " ")}."
  end

  defp humanize_missing(_), do: ""

  defp humanize_unknown(item) when is_binary(item), do: item

  defp humanize_unknown(%{} = item) do
    pick_string(item, [:question, "question", :title, "title", :reason, "reason"], "")
  end

  defp humanize_unknown(_), do: ""

  defp capability_trace(envelope) do
    telemetry =
      get_in_either(envelope, [:pipeline_telemetry, :stages]) ||
        get_in_either(envelope, [:pipeline_telemetry]) ||
        %{}

    cond do
      is_map(telemetry) and map_size(telemetry) > 0 ->
        telemetry
        |> Enum.map(fn {stage, info} ->
          %{
            stage: to_string_safe(stage),
            duration_ms: telemetry_duration(info),
            module: telemetry_module(info)
          }
        end)
        |> Enum.sort_by(& &1.stage)

      is_list(telemetry) ->
        Enum.map(telemetry, fn info ->
          %{
            stage: pick_string(info, [:stage, "stage"], "unknown"),
            duration_ms: telemetry_duration(info),
            module: telemetry_module(info)
          }
        end)

      true ->
        []
    end
  end

  defp telemetry_duration(info) when is_map(info) do
    info
    |> pick_first([:duration_ms, "duration_ms", :duration, "duration"])
    |> to_float()
  end

  defp telemetry_duration(_), do: nil

  defp telemetry_module(info) when is_map(info) do
    pick_string(info, [:module, "module", :engine, "engine"], "")
  end

  defp telemetry_module(_), do: ""

  # --- helpers ------------------------------------------------------------

  defp get_in_either(map, path) when is_map(map) do
    Enum.reduce_while(path, map, fn key, acc ->
      cond do
        is_map(acc) and Map.has_key?(acc, key) ->
          {:cont, Map.get(acc, key)}

        is_map(acc) and is_atom(key) and Map.has_key?(acc, Atom.to_string(key)) ->
          {:cont, Map.get(acc, Atom.to_string(key))}

        is_map(acc) and is_binary(key) ->
          atom_key = safe_atom(key)
          if atom_key && Map.has_key?(acc, atom_key), do: {:cont, Map.get(acc, atom_key)}, else: {:halt, nil}

        true ->
          {:halt, nil}
      end
    end)
    |> case do
      ^map -> nil
      other -> other
    end
  end

  defp get_in_either(_, _), do: nil

  # SEAL:STRING_TO_ATOM_OK — restricted to keys we already see in envelopes
  defp safe_atom(string) when is_binary(string) do
    String.to_existing_atom(string)
  rescue
    ArgumentError -> nil
  end

  defp pick_first(map, keys) when is_map(map) do
    Enum.find_value(keys, fn k ->
      case Map.get(map, k) do
        nil -> nil
        v -> v
      end
    end)
  end

  defp pick_first(_, _), do: nil

  defp pick_string(map, keys, default) do
    case pick_first(map, keys) do
      nil -> default
      v when is_binary(v) -> v
      v -> to_string_safe(v)
    end
  end

  defp to_string_safe(nil), do: ""
  defp to_string_safe(v) when is_binary(v), do: v
  defp to_string_safe(v) when is_atom(v), do: Atom.to_string(v)
  defp to_string_safe(v), do: inspect(v)

  defp to_float(nil), do: nil
  defp to_float(v) when is_float(v), do: v
  defp to_float(v) when is_integer(v), do: v / 1.0

  defp to_float(v) when is_binary(v) do
    case Float.parse(v) do
      {f, _} -> f
      :error -> nil
    end
  end

  defp to_float(_), do: nil
end
