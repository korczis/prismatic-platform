defmodule Prismatic.MA.EntityResolver do
  @moduledoc """
  Entity resolution: Name → IČO using existing Czech OSINT infrastructure.

  Uses Prismatic.OSINT.CzechLegal.Clients.CommercialRegister for:
  - Name matching with fuzzy scoring
  - IČO validation
  - Confidence calculation

  ## Example

      iex> EntityResolver.resolve(%{name: "ORLEN Česká republika a.s."})
      {:ok, %{
        name: "ORLEN Česká republika, a.s.",
        ico: "12345678",
        confidence: 0.95
      }}
  """

  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
  require Logger

  @type resolve_input :: %{name: String.t()} | %{ico: String.t()}
  @type resolve_result :: {:ok, Prismatic.MA.Types.subject_ref()} | {:error, atom()}

  @doc """
  Resolve entity by name or IČO.

  Returns SubjectRef with confidence score.
  """
  @spec resolve(resolve_input()) :: resolve_result()
  def resolve(%{ico: ico}) when is_binary(ico) do
    Logger.info("Resolving entity by IČO: #{ico}")

    case CommercialRegister.search_by_ico(ico) do
      {:ok, []} ->
        {:error, :not_found}

      {:ok, [result | _]} ->
        {:ok,
         %{
           name: result.company_name,
           ico: ico,
           confidence: 1.0
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec resolve(term()) :: term()
  def resolve(%{name: name}) when is_binary(name) do
    Logger.info("Resolving entity by name: #{name}")

    case CommercialRegister.search_by_name(name) do
      {:ok, []} ->
        {:error, :not_found}

      {:ok, candidates} ->
        scored_candidates = score_candidates(candidates, name)
        select_best_match(scored_candidates, name)

      {:error, reason} ->
        {:error, reason}
    end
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

  defp select_best_match([], _query_name) do
    {:error, :not_found}
  end

  defp select_best_match([best | rest], query_name) do
    cond do
      # High confidence - auto-select
      best.score >= 0.95 ->
        Logger.info("High confidence match (#{best.score}): #{best.company_name} (#{best.ico})")

        {:ok,
         %{
           name: best.company_name,
           ico: best.ico,
           confidence: best.score
         }}

      # Medium confidence - return with warning
      best.score >= 0.7 ->
        Logger.warning(
          "Medium confidence match (#{best.score}): #{best.company_name} (#{best.ico}). Consider manual verification."
        )

        {:ok,
         %{
           name: best.company_name,
           ico: best.ico,
           confidence: best.score
         }}

      # Low confidence - ambiguous
      true ->
        Logger.warning("Low confidence matches for '#{query_name}':")

        Enum.each([best | rest], fn candidate ->
          Logger.warning(
            "  - #{candidate.company_name} (#{candidate.ico}) - score: #{candidate.score}"
          )
        end)

        {:error, :ambiguous}
    end
  end
end
