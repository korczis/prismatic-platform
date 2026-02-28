defmodule Prismatic.LLM.PromptLibrary do
  @moduledoc """
  Minimal prompt library for managing LLM prompts.

  Provides a simple key-value store for prompts with search capabilities.
  Currently backed by ETS for simplicity.

  ## Examples

      iex> {:ok, _} = Prismatic.LLM.PromptLibrary.start_link([])
      iex> Prismatic.LLM.PromptLibrary.get("nonexistent")
      {:error, :not_found}

      iex> {:ok, prompts} = Prismatic.LLM.PromptLibrary.list()
      iex> is_list(prompts)
      true

      iex> {:ok, results} = Prismatic.LLM.PromptLibrary.search("test")
      iex> is_list(results)
      true

  """

  use GenServer

  require Logger

  @table_name :prompt_library

  # Client API

  @doc """
  Starts the PromptLibrary GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get a prompt by its key.

  ## Examples

      iex> Prismatic.LLM.PromptLibrary.get("my_prompt")
      {:ok, %{key: "my_prompt", content: "...", metadata: %{}}}

      iex> Prismatic.LLM.PromptLibrary.get("nonexistent")
      {:error, :not_found}

  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(key) when is_binary(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, prompt}] -> {:ok, prompt}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Search for prompts by keyword.

  Returns all prompts that match the search term in their key, content, or metadata.

  ## Examples

      iex> {:ok, results} = Prismatic.LLM.PromptLibrary.search("analysis")
      iex> is_list(results)
      true

  """
  @spec search(String.t()) :: {:ok, list(map())}
  def search(term) when is_binary(term) do
    search_term = String.downcase(term)

    results =
      :ets.tab2list(@table_name)
      |> Enum.filter(fn {_key, prompt} ->
        matches_search?(prompt, search_term)
      end)
      |> Enum.map(fn {_key, prompt} -> prompt end)

    {:ok, results}
  end

  @doc """
  List all prompts with optional filtering.

  ## Options

    * `:limit` - Maximum number of prompts to return (default: 100)
    * `:offset` - Number of prompts to skip (default: 0)

  ## Examples

      iex> {:ok, prompts} = Prismatic.LLM.PromptLibrary.list()
      iex> is_list(prompts)
      true

      iex> {:ok, prompts} = Prismatic.LLM.PromptLibrary.list(limit: 10)
      iex> length(prompts) <= 10
      true

  """
  @spec list(keyword()) :: {:ok, list(map())}
  def list(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    prompts =
      :ets.tab2list(@table_name)
      |> Enum.map(fn {_key, prompt} -> prompt end)
      |> Enum.drop(offset)
      |> Enum.take(limit)

    {:ok, prompts}
  end

  @doc """
  Store a prompt in the library.

  This is a helper function for development and testing.
  In production, prompts should be loaded from a persistent store.

  ## Examples

      iex> prompt = %{key: "test", content: "Test prompt", metadata: %{}}
      iex> :ok = Prismatic.LLM.PromptLibrary.put("test", prompt)

  """
  @spec put(String.t(), map()) :: :ok
  def put(key, prompt) when is_binary(key) and is_map(prompt) do
    :ets.insert(@table_name, {key, prompt})
    :ok
  end

  @doc """
  Delete a prompt from the library.

  ## Examples

      iex> :ok = Prismatic.LLM.PromptLibrary.delete("test")

  """
  @spec delete(String.t()) :: :ok
  def delete(key) when is_binary(key) do
    :ets.delete(@table_name, key)
    :ok
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])

    Logger.info("PromptLibrary started with ETS backing store")

    # @todo: wire real persistent store (Repo/Mnesia)
    # For now, ETS provides fast in-memory storage

    {:ok, %{table: table}}
  end

  @impl true
  def handle_call(:count, _from, state) do
    count = :ets.info(@table_name, :size)
    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_call(_msg, _from, state) do
    {:reply, {:error, :unknown_call}, state}
  end

  # Private Helpers

  defp matches_search?(prompt, search_term) do
    key = Map.get(prompt, :key)
    content = Map.get(prompt, :content)
    metadata = Map.get(prompt, :metadata)

    key_match = key && String.contains?(String.downcase(key), search_term)
    content_match = content && String.contains?(String.downcase(content), search_term)
    metadata_match = metadata && metadata_contains?(metadata, search_term)

    key_match || content_match || metadata_match
  end

  defp metadata_contains?(metadata, search_term) when is_map(metadata) do
    metadata
    |> Map.values()
    |> Enum.any?(fn value ->
      is_binary(value) && String.contains?(String.downcase(value), search_term)
    end)
  end

  defp metadata_contains?(_metadata, _search_term), do: false
end
