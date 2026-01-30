defmodule PrismaticOsintEuInstitutions.Domain.MultilingualSearch do
  @moduledoc """
  Multilingual search capabilities across 24 official EU languages.

  Handles language detection, translation routing, and result normalization
  across all EU institutional sources.
  """

  @eu_languages ~w(bg cs da de el en es et fi fr ga hr hu it lt lv mt nl pl pt ro sk sl sv)

  @doc "Detect language of query text"
  @spec detect_language(String.t()) :: {:ok, String.t()} | {:error, term()}
  def detect_language(text) when is_binary(text) do
    # Mock implementation - would use external language detection service
    {:ok, "en"}
  end

  @doc "Search across all languages with automatic translation"
  @spec search_multilingual(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_multilingual(query, opts \\ []) do
    target_languages = Keyword.get(opts, :languages, ["en"])

    tasks =
      Enum.map(target_languages, fn lang ->
        Task.async(fn ->
          translated_query = translate_query(query, lang)
          {lang, PrismaticOsintEuInstitutions.Domain.search_all(translated_query, language: lang)}
        end)
      end)

    results = Task.await_many(tasks, 30_000)

    combined =
      Enum.flat_map(results, fn
        {_lang, {:ok, res}} -> res
        _ -> []
      end)

    {:ok, deduplicate_results(combined)}
  end

  @doc "Translate query to target language"
  @spec translate_query(String.t(), String.t()) :: String.t()
  def translate_query(query, target_lang) when target_lang in @eu_languages do
    # Mock implementation - would use translation API
    query
  end

  defp deduplicate_results(results) do
    results
    |> Enum.uniq_by(& &1.source_id)
    |> Enum.sort_by(& &1.confidence, :desc)
  end
end
