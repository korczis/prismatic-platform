defmodule Prismatic.MA.EntityResolver do
  @moduledoc """
  Entity resolution: Name → IČO using existing Czech OSINT infrastructure.

  Uses Prismatic.OSINT.CzechLegal.Clients.CommercialRegister for:
  - Name matching with fuzzy scoring
  - IČO validation
  - Confidence calculation

  ## Example (live register call, not a doctest)

      EntityResolver.resolve(%{ico: "25725882"})
      #=> {:ok, %{name: "REDACTED a.s.", ico: "25725882", confidence: 1.0,
      #=>         subjekt_id: "515574", struck_off: false}}

  "The register lists no such subject" (`{:error, :not_found}`) and "the
  register could not be read" (`{:error, {:registry_unavailable, reason}}`)
  are different answers and are never merged.
  """

  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
  require Logger

  @type resolve_input :: %{name: String.t()} | %{ico: String.t()}

  @typedoc """
  Why resolution did not produce a subject.

    * `:not_found` — the register answered and lists no such subject.
    * `{:ambiguous, %{candidates: [...], total: n, truncated: boolean}}` — the
      register answered, but no single subject can be chosen: no candidate
      scores high enough, or several different subjects share the best score.
      Up to ten candidates are listed (name, IČO, `subjekt_id`, `struck_off`,
      score). `truncated: true` means the register cut its list off.
    * `:invalid_ico` / `:invalid_name` — the input cannot be searched.
    * `{:registry_unavailable, reason}` — the register could not be read
      (transport failure, HTTP error, a page that is not a result list). This
      says nothing about whether the subject exists.
  """
  @type resolve_error ::
          :not_found
          | {:ambiguous, map()}
          | :invalid_ico
          | :invalid_name
          | {:registry_unavailable, term()}

  @type resolve_result :: {:ok, Prismatic.MA.Types.subject_ref()} | {:error, resolve_error()}

  @input_errors [:invalid_ico, :invalid_name]

  @doc """
  Resolve entity by name or IČO.

  Returns a subject reference with a confidence score and the register's own
  `subjekt_id`. `{:error, :not_found}` is returned only when the register
  confirmed an empty result; every failure to read it is
  `{:error, {:registry_unavailable, reason}}`.
  """
  @spec resolve(resolve_input()) :: resolve_result()
  def resolve(%{ico: ico}) when is_binary(ico) do
    Logger.info("Resolving entity by IČO: #{ico}")

    case CommercialRegister.search_by_ico(ico) do
      {:ok, []} ->
        {:error, :not_found}

      {:ok, hits} ->
        select_by_ico(hits, ico)

      {:error, reason} ->
        resolution_error(reason)
    end
  end

  def resolve(%{name: name}) when is_binary(name) do
    Logger.info("Resolving entity by name: #{name}")

    case CommercialRegister.search_page_by_name(name) do
      {:ok, %{hits: [], truncated: false}} ->
        {:error, :not_found}

      {:ok, page} ->
        page.hits
        |> score_candidates(name)
        |> select_best_match(page.truncated)

      {:error, reason} ->
        resolution_error(reason)
    end
  end

  defp resolution_error(reason) when reason in @input_errors, do: {:error, reason}
  defp resolution_error(reason), do: {:error, {:registry_unavailable, reason}}

  # The register is asked for one IČO; a hit that carries a different one means
  # the page was not what we think it is, so it is not accepted as a match.
  defp select_by_ico(hits, requested_ico) do
    wanted = requested_ico |> String.replace(~r/\D/, "") |> String.pad_leading(8, "0")

    case Enum.filter(hits, &(&1.ico == wanted)) do
      [] ->
        {:error, {:registry_unavailable, {:ico_mismatch, Enum.map(hits, & &1.ico)}}}

      matching ->
        # Prefer the live subject when a struck-off one shares the IČO.
        hit = Enum.find(matching, hd(matching), &(not &1.struck_off))
        {:ok, subject_ref(hit, 1.0)}
    end
  end

  defp subject_ref(hit, confidence, extra \\ %{}) do
    Map.merge(
      %{
        name: hit.company_name,
        ico: hit.ico,
        confidence: confidence,
        subjekt_id: hit.subjekt_id,
        struck_off: hit.struck_off
      },
      extra
    )
  end

  # Score candidates based on name similarity
  defp score_candidates(candidates, query_name) do
    normalized_query = normalize_string(query_name)

    Enum.map(candidates, fn candidate ->
      normalized_name = normalize_string(candidate.company_name)

      score =
        0.0
        # Exact match (case-insensitive, normalized)
        |> add_score(normalized_name == normalized_query, 0.6)
        # Starts with
        |> add_score(String.starts_with?(normalized_name, normalized_query), 0.2)
        # Contains
        |> add_score(String.contains?(normalized_name, normalized_query), 0.1)
        # Legal form match (a.s., s.r.o., etc.)
        |> add_score(legal_form_match?(normalized_name, normalized_query), 0.1)

      Map.put(candidate, :score, score)
    end)
    |> Enum.sort_by(& &1.score, :desc)
  end

  defp add_score(current_score, true, points), do: current_score + points
  defp add_score(current_score, false, _points), do: current_score

  defp legal_form_match?(name1, name2) do
    forms = ~w(a.s. s.r.o. v.o.s. k.s.)

    form1 = Enum.find(forms, fn form -> String.contains?(name1, form) end)
    form2 = Enum.find(forms, fn form -> String.contains?(name2, form) end)

    form1 == form2 and form1 != nil
  end

  defp normalize_string(str) do
    str
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    # Remove diacritics (simplified - proper implementation would use Unicode normalization)
    |> String.replace("á", "a")
    |> String.replace("č", "c")
    |> String.replace("ď", "d")
    |> String.replace("é", "e")
    |> String.replace("ě", "e")
    |> String.replace("í", "i")
    |> String.replace("ň", "n")
    |> String.replace("ó", "o")
    |> String.replace("ř", "r")
    |> String.replace("š", "s")
    |> String.replace("ť", "t")
    |> String.replace("ú", "u")
    |> String.replace("ů", "u")
    |> String.replace("ý", "y")
    |> String.replace("ž", "z")
  end

  @confident_score 0.7
  @listed_candidates 10

  # Candidates arrive sorted by score, best first.
  #
  #   * Best score below the threshold: nothing is good enough -> :ambiguous.
  #   * Several subjects share the best score: a tie between different
  #     subjects is never broken by list order. Live subjects are preferred
  #     over struck-off ones, but only when that leaves exactly one.
  #   * The register cut the list off: a match found is returned, flagged, as
  #     an equally good one may lie beyond the cut.
  defp select_best_match([], truncated), do: ambiguous([], truncated)

  defp select_best_match([best | _rest] = candidates, truncated) do
    tied = candidates |> Enum.filter(&(&1.score == best.score)) |> one_row_per_subject()

    cond do
      best.score < @confident_score ->
        ambiguous(candidates, truncated)

      match?([_only], tied) ->
        confident(hd(tied), truncated)

      true ->
        case Enum.reject(tied, & &1.struck_off) do
          [only_live] -> confident(only_live, truncated)
          _none_or_several -> ambiguous(tied, truncated)
        end
    end
  end

  defp identity(candidate), do: candidate.ico || {:subjekt_id, candidate.subjekt_id}

  # One IČO can come back as two rows, a struck-off registration and the live one
  # (the register is asked with jenPlatne=VSECHNY). Rows of one subject collapse
  # to its live registration when there is one; the register's order is kept.
  defp one_row_per_subject(candidates) do
    live =
      candidates
      |> Enum.reject(& &1.struck_off)
      |> Enum.reverse()
      |> Map.new(&{identity(&1), &1})

    candidates
    |> Enum.uniq_by(&identity/1)
    |> Enum.map(&Map.get(live, identity(&1), &1))
  end

  defp confident(candidate, truncated) do
    Logger.info(
      "Name match (score #{candidate.score}): #{candidate.company_name} (#{candidate.ico})" <>
        if(truncated, do: "; the register cut the candidate list off", else: "")
    )

    {:ok, subject_ref(candidate, candidate.score, %{candidates_truncated: truncated})}
  end

  defp ambiguous(candidates, truncated) do
    listed =
      candidates
      |> Enum.take(@listed_candidates)
      |> Enum.map(&Map.take(&1, [:company_name, :ico, :subjekt_id, :struck_off, :score]))

    Logger.warning("No single confident name match among #{length(candidates)} candidate(s)")
    {:error, {:ambiguous, %{candidates: listed, total: length(candidates), truncated: truncated}}}
  end
end
