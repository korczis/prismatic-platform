defmodule PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter do
  @moduledoc """
  KuzuDB graph adapter — placeholder, not yet implemented.

  `PrismaticClaude.SessionContext.KnowledgeGraph` builds and queries a session
  knowledge graph through this adapter. A real KuzuDB integration does not yet
  exist for this code path (the `prismatic_claude` app does not depend on the
  `prismatic_storage_kuzudb` app), so this co-located placeholder provides the
  minimal `new/1` and `query/2,3` surface those callers expect.

  Every query returns `{:ok, []}` — the safe empty graph result — so graph
  construction and traversal stay functional and warning-free until a real
  adapter is wired in.
  """

  @typedoc "Opaque adapter handle returned by `new/1`."
  @type t :: %__MODULE__{url: String.t() | nil, db: String.t() | nil}

  defstruct url: nil, db: nil

  @doc """
  Build an adapter handle from connection options.

  Placeholder implementation: captures `:url` and `:db` for inspection but opens
  no connection.

  ## Examples

      iex> adapter = PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.new(url: "http://localhost:8000", db: "g")
      iex> adapter.db
      "g"
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{url: Keyword.get(opts, :url), db: Keyword.get(opts, :db)}
  end

  @doc """
  Execute a graph query against the adapter.

  Placeholder implementation: always returns `{:ok, []}`. The `adapter`, `query`
  map (e.g. `%{cypher: ...}`), and optional `params` are accepted for API
  compatibility but ignored.

  ## Examples

      iex> adapter = PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.new([])
      iex> PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter.query(adapter, %{cypher: "MATCH (n) RETURN n"})
      {:ok, []}
  """
  @spec query(t(), map(), map()) :: {:ok, []}
  def query(_adapter, _query, _params \\ %{}), do: {:ok, []}
end
