defmodule PrismaticWeb.LLM.Search.MeilisearchBridge do
  @moduledoc """
  Adaptive Meilisearch bridge for LLM content indexing and search.

  This module provides full-text search across LLM conversations, turns, prompts,
  and other content. It uses a **runtime adaptive** strategy:

  1. **Primary**: Attempts Meilisearch via HTTP (Req) using `MEILISEARCH_URL`
     and `MEILISEARCH_MASTER_KEY` environment variables.
  2. **Fallback**: If Meilisearch is unavailable (connection refused, timeout,
     missing config), falls back to Ecto-based database queries with
     `ILIKE` full-text filtering.

  No compile-time feature flags are used. Every call probes Meilisearch at
  runtime so the system adapts automatically when Meilisearch becomes
  available or goes down.

  ## Indices

  - `llm_turns`: Individual conversation turns
  - `llm_prompts`: Prompt library content

  ## Configuration

  Set environment variables to enable real Meilisearch integration:

  - `MEILISEARCH_URL` (default: http://localhost:7700)
  - `MEILISEARCH_MASTER_KEY` (required for authentication)

  When these are not set or the server is unreachable, all operations
  gracefully degrade to database-backed search.
  """

  import Ecto.Query

  alias PrismaticWeb.Schemas.LlmPrompts
  alias PrismaticWeb.Schemas.LlmTurns

  require Logger

  @type search_result :: %{
          id: String.t(),
          content: String.t(),
          score: float(),
          highlights: map(),
          metadata: map()
        }

  @type search_opts :: %{
          index: String.t(),
          query: String.t(),
          facets: map(),
          limit: pos_integer(),
          offset: non_neg_integer(),
          sort: [String.t()]
        }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Indexes a turn for full-text search.

  Attempts Meilisearch first; on failure logs a warning and returns `:ok`
  (the turn is already persisted in the database and searchable via fallback).

  ## Examples

      iex> turn = %LlmTurns{id: "turn-123", content: "Hello world"}
      iex> MeilisearchBridge.index_turn!(turn)
      :ok
  """
  @spec index_turn!(LlmTurns.t()) :: :ok | {:error, term()}
  def index_turn!(%LlmTurns{} = turn) do
    case meilisearch_post("llm_turns", turn_to_doc(turn)) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.debug("Meilisearch index_turn! unavailable (#{inspect(reason)}), data persisted in DB")
        :ok
    end
  end

  @doc """
  Indexes a prompt for full-text search.

  Attempts Meilisearch first; on failure logs a warning and returns `:ok`
  (the prompt is already persisted in the database and searchable via fallback).

  ## Examples

      iex> prompt = %LlmPrompts{id: "prompt-123", body: "System prompt"}
      iex> MeilisearchBridge.index_prompt!(prompt)
      :ok
  """
  @spec index_prompt!(LlmPrompts.t()) :: :ok | {:error, term()}
  def index_prompt!(%LlmPrompts{} = prompt) do
    case meilisearch_post("llm_prompts", prompt_to_doc(prompt)) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.debug("Meilisearch index_prompt! unavailable (#{inspect(reason)}), data persisted in DB")
        :ok
    end
  end

  @doc """
  Searches across indexed content.

  Tries Meilisearch first. If unavailable, falls back to an Ecto ILIKE
  query against the corresponding database table.

  ## Parameters

  - `opts` - Search options map with keys: `:index`, `:query`, `:limit`, `:offset`, `:facets`

  ## Examples

      iex> opts = %{index: "llm_turns", query: "artificial intelligence", limit: 10}
      iex> {:ok, results} = MeilisearchBridge.search(opts)
  """
  @spec search(search_opts()) :: {:ok, [search_result()]} | {:error, term()}
  def search(opts) do
    case meilisearch_search(opts) do
      {:ok, results} ->
        {:ok, results}

      {:error, reason} ->
        Logger.debug("Meilisearch search unavailable (#{inspect(reason)}), using DB fallback")
        ecto_search(opts)
    end
  end

  @doc """
  Removes content from the search index.

  Attempts Meilisearch deletion; on failure returns `:ok` since the
  authoritative delete happens in the database layer.

  ## Examples

      iex> MeilisearchBridge.delete_document("llm_turns", "turn-123")
      :ok
  """
  @spec delete_document(String.t(), String.t()) :: :ok | {:error, term()}
  def delete_document(index, id) do
    case meilisearch_delete(index, id) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.debug("Meilisearch delete unavailable (#{inspect(reason)}), DB is authoritative")
        :ok
    end
  end

  @doc """
  Gets statistics about the search indices.

  Returns real Meilisearch stats when available, otherwise returns
  counts from the database tables.
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    case meilisearch_stats() do
      {:ok, stats} ->
        {:ok, stats}

      {:error, reason} ->
        Logger.debug("Meilisearch stats unavailable (#{inspect(reason)}), using DB counts")
        ecto_stats()
    end
  end

  # ---------------------------------------------------------------------------
  # Meilisearch HTTP operations (runtime, no compile-time flags)
  # ---------------------------------------------------------------------------

  @spec meilisearch_config() :: {String.t(), String.t()}
  defp meilisearch_config do
    url = System.get_env("MEILISEARCH_URL") || "http://localhost:7700"
    key = System.get_env("MEILISEARCH_MASTER_KEY") || ""
    {url, key}
  end

  @spec meilisearch_headers(String.t()) :: [{String.t(), String.t()}]
  defp meilisearch_headers(key) do
    [{"X-Meili-API-Key", key}]
  end

  defp meilisearch_post(index, doc) do
    {url, key} = meilisearch_config()

    "#{url}/indexes/#{index}/documents"
    |> Req.post(
      json: [doc],
      headers: meilisearch_headers(key),
      connect_options: [timeout: 5_000],
      receive_timeout: 10_000
    )
    |> case do
      {:ok, %{status: status}} when status in 200..299 -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:http, status, body}}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e in [Req.TransportError, Mint.TransportError] -> {:error, e}
  end

  defp meilisearch_search(opts) do
    {url, key} = meilisearch_config()
    index = Map.get(opts, :index, "llm_turns")
    query = Map.get(opts, :query, "")
    limit = Map.get(opts, :limit, 10)
    offset = Map.get(opts, :offset, 0)
    params = %{q: query, limit: limit, offset: offset}

    case Req.get("#{url}/indexes/#{index}/search",
           params: params,
           headers: meilisearch_headers(key),
           connect_options: [timeout: 5_000],
           receive_timeout: 10_000
         ) do
      {:ok, %{status: 200, body: body}} ->
        results =
          Enum.map(body["hits"] || [], fn hit ->
            %{
              id: hit["id"],
              content: hit["content"] || hit["body"],
              score: hit["_rankingScore"] || 1.0,
              highlights: %{},
              metadata: Map.drop(hit, ["id", "content", "body"])
            }
          end)

        {:ok, results}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e in [Req.TransportError, Mint.TransportError] -> {:error, e}
  end

  defp meilisearch_delete(index, id) do
    {url, key} = meilisearch_config()

    case Req.delete("#{url}/indexes/#{index}/documents/#{id}",
           headers: meilisearch_headers(key),
           connect_options: [timeout: 5_000],
           receive_timeout: 10_000
         ) do
      {:ok, %{status: status}} when status in 200..299 -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:http, status, body}}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e in [Req.TransportError, Mint.TransportError] -> {:error, e}
  end

  defp meilisearch_stats do
    {url, key} = meilisearch_config()

    case Req.get("#{url}/stats",
           headers: meilisearch_headers(key),
           connect_options: [timeout: 5_000],
           receive_timeout: 10_000
         ) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      {:ok, %{status: status, body: body}} -> {:error, {:http, status, body}}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e in [Req.TransportError, Mint.TransportError] -> {:error, e}
  end

  # ---------------------------------------------------------------------------
  # Ecto fallback operations (real data, no demo/fake results)
  # ---------------------------------------------------------------------------

  defp ecto_search(opts) do
    index = Map.get(opts, :index, "llm_turns")
    query = Map.get(opts, :query, "")
    limit = Map.get(opts, :limit, 10)
    offset = Map.get(opts, :offset, 0)

    case index do
      "llm_turns" -> ecto_search_turns(query, limit, offset)
      "llm_prompts" -> ecto_search_prompts(query, limit, offset)
      _ -> {:ok, []}
    end
  rescue
    e in [DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.warning("DB fallback search failed: #{Exception.message(e)}")
      {:ok, []}
  end

  defp ecto_search_turns(query, limit, offset) do
    pattern = "%#{sanitize_like(query)}%"

    results =
      from(t in LlmTurns,
        where: ilike(t.content, ^pattern),
        order_by: [desc: t.inserted_at],
        limit: ^limit,
        offset: ^offset
      )
      |> repo().all()
      |> Enum.with_index(1)
      |> Enum.map(fn {turn, idx} ->
        %{
          id: turn.id,
          content: turn.content || "",
          score: 1.0 / idx,
          highlights: %{},
          metadata: %{
            provider: turn.provider,
            model: turn.model,
            created_at: turn.inserted_at
          }
        }
      end)

    {:ok, results}
  end

  defp ecto_search_prompts(query, limit, offset) do
    pattern = "%#{sanitize_like(query)}%"

    results =
      from(p in LlmPrompts,
        where: ilike(p.title, ^pattern) or ilike(p.body, ^pattern),
        order_by: [desc: p.inserted_at],
        limit: ^limit,
        offset: ^offset
      )
      |> repo().all()
      |> Enum.with_index(1)
      |> Enum.map(fn {prompt, idx} ->
        %{
          id: prompt.id,
          content: prompt.body || prompt.title || "",
          score: 1.0 / idx,
          highlights: %{},
          metadata: %{
            title: prompt.title,
            slug: prompt.slug,
            status: prompt.status,
            created_at: prompt.inserted_at
          }
        }
      end)

    {:ok, results}
  end

  defp ecto_stats do
    turns_count =
      try do
        repo().aggregate(LlmTurns, :count)
      rescue
        _ in [DBConnection.ConnectionError, Postgrex.Error] -> 0
      end

    prompts_count =
      try do
        repo().aggregate(LlmPrompts, :count)
      rescue
        _ in [DBConnection.ConnectionError, Postgrex.Error] -> 0
      end

    {:ok,
     %{
       llm_turns: %{
         document_count: turns_count,
         source: "database"
       },
       llm_prompts: %{
         document_count: prompts_count,
         source: "database"
       }
     }}
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp turn_to_doc(%LlmTurns{} = turn) do
    %{
      id: turn.id,
      content: turn.content,
      thread_id: turn.thread_id,
      provider: turn.provider,
      model: turn.model,
      created_at: turn.inserted_at
    }
  end

  defp prompt_to_doc(%LlmPrompts{} = prompt) do
    %{
      id: prompt.id,
      body: prompt.body,
      title: prompt.title,
      tags: Map.get(prompt, :tags, []),
      created_at: prompt.inserted_at
    }
  end

  @spec sanitize_like(String.t()) :: String.t()
  defp sanitize_like(input) when is_binary(input) do
    input
    |> String.replace("\\", "\\\\")
    |> String.replace("%", "\\%")
    |> String.replace("_", "\\_")
  end

  defp sanitize_like(_), do: ""

  defp repo do
    Application.get_env(:prismatic_web, :repo, Prismatic.Repo)
  end
end
