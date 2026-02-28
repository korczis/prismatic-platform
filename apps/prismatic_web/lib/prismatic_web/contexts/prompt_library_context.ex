defmodule PrismaticWeb.Contexts.PromptLibraryContext do
  @moduledoc """
  Context module for prompt library operations backed by Meilisearch.

  Provides read-only operations for prompts indexed from
  `apps/prismatic/priv/prompts/` via `Prismatic.PromptLibrary.PromptIndexer`.

  All data is served from Meilisearch with full-text search, typo tolerance,
  and faceted filtering. No PostgreSQL dependency for browsing.
  """

  alias Prismatic.PromptLibrary.PromptIndexer

  @doc """
  Returns the list of prompts with optional filtering.

  ## Options

  - `:category` - Filter by category
  - `:prompt_type` - Filter by prompt type
  - `:provider` - Filter by AI provider
  - `:complexity` - Filter by complexity level
  - `:limit` - Maximum results (default: 1000)
  """
  @spec list_prompts(keyword()) :: [map()]
  def list_prompts(opts \\ []) do
    case PromptIndexer.list_all(opts) do
      {:ok, prompts} -> atomize_prompts(prompts)
      {:error, _} -> []
    end
  end

  @doc """
  Gets a single prompt by ID (slug). Raises if not found.
  """
  @spec get_prompt!(String.t()) :: map()
  def get_prompt!(id) do
    case PromptIndexer.get_by_slug(id) do
      {:ok, prompt} -> atomize_prompt(prompt)
      {:error, _} -> raise "Prompt not found: #{id}"
    end
  end

  @doc """
  Gets a single prompt by slug. Returns `{:ok, prompt}` or `{:error, :not_found}`.
  """
  @spec get_prompt_by_slug(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_prompt_by_slug(slug) do
    case PromptIndexer.get_by_slug(slug) do
      {:ok, prompt} -> {:ok, atomize_prompt(prompt)}
      {:error, _} -> {:error, :not_found}
    end
  end

  @doc """
  Search prompts by text using Meilisearch full-text search.
  """
  @spec search_prompts(String.t()) :: [map()]
  def search_prompts(search_text) when is_binary(search_text) and search_text != "" do
    case PromptIndexer.search(search_text, limit: 100) do
      {:ok, results} -> atomize_prompts(results)
      {:error, _} -> []
    end
  end

  def search_prompts(_), do: []

  @doc """
  Get prompts by category.
  """
  @spec get_prompts_by_category(String.t()) :: [map()]
  def get_prompts_by_category(category) when is_binary(category) do
    list_prompts(category: category)
  end

  @doc """
  Get related prompts for a given prompt slug.
  """
  @spec get_related_prompts(String.t()) :: [map()]
  def get_related_prompts(slug) do
    case get_prompt_by_slug(slug) do
      {:ok, %{related_prompts: related_slugs}} when is_list(related_slugs) ->
        related_slugs
        |> Enum.map(fn related_slug ->
          case PromptIndexer.get_by_slug(related_slug) do
            {:ok, prompt} -> atomize_prompt(prompt)
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  @doc """
  Trigger prompt indexing from priv/prompts files.
  """
  @spec seed_prompts() :: :ok
  def seed_prompts do
    PromptIndexer.load_all_prompts(force_reload: true)
    :ok
  end

  @doc """
  Returns the total count of indexed prompts.
  """
  @spec prompt_count() :: non_neg_integer()
  def prompt_count do
    case PromptIndexer.count() do
      {:ok, count} -> count
      _ -> 0
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Atomize keys for LiveView compatibility
  # ---------------------------------------------------------------------------

  @spec atomize_prompts([map()]) :: [map()]
  defp atomize_prompts(prompts) when is_list(prompts) do
    Enum.map(prompts, &atomize_prompt/1)
  end

  @spec atomize_prompt(map()) :: map()
  defp atomize_prompt(prompt) when is_map(prompt) do
    %{
      id: get_string(prompt, "id"),
      title: get_string(prompt, "title"),
      description: get_string(prompt, "description"),
      content: get_string(prompt, "content"),
      category: get_string(prompt, "category"),
      prompt_type: get_string(prompt, "prompt_type"),
      tags: get_list(prompt, "tags"),
      source: get_string(prompt, "source"),
      source_file: get_string(prompt, "source_file"),
      provider: get_string(prompt, "provider"),
      variables: get_list(prompt, "variables"),
      complexity: get_string(prompt, "complexity"),
      stability: get_string(prompt, "stability"),
      token_estimate: get_value(prompt, "token_estimate", 0),
      use_cases: get_list(prompt, "use_cases"),
      related_prompts: get_list(prompt, "related_prompts"),
      weight: get_value(prompt, "weight", 50),
      date_created: get_string(prompt, "date_created"),
      date_updated: get_string(prompt, "date_updated"),
      content_length: get_value(prompt, "content_length", 0),
      indexed_at: get_string(prompt, "indexed_at")
    }
  end

  defp get_string(map, key) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key), "")
  rescue
    ArgumentError -> Map.get(map, key, "")
  end

  defp get_list(map, key) do
    val = Map.get(map, key) || Map.get(map, String.to_existing_atom(key), [])

    if is_list(val), do: val, else: []
  rescue
    ArgumentError ->
      val = Map.get(map, key, [])
      if is_list(val), do: val, else: []
  end

  defp get_value(map, key, default) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key), default)
  rescue
    ArgumentError -> Map.get(map, key, default)
  end
end
