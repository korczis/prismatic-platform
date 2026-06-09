defmodule PrismaticClaude.SessionContext.KuzuDBAdapter do
  @moduledoc """
  Null-object KuzuDB graph adapter for session-context knowledge graphs.

  `PrismaticClaude.SessionContext.KnowledgeGraph` builds and queries a session
  knowledge graph through this adapter. The `prismatic_claude` app does not
  depend on the `prismatic_storage_kuzudb` app, so this adapter is intentionally
  a no-op backend: it accepts the full call surface (`new/1`, `query/2,3`) and
  returns the empty-graph result `{:ok, []}`.

  This keeps graph construction and traversal functional in deployments where no
  KuzuDB backend is wired in. It lives under the `PrismaticClaude` namespace (not
  `PrismaticStorageKuzuDB`) so it never collides with the real adapter module in
  the shared umbrella VM.
  """

  @typedoc "Opaque adapter handle returned by `new/1`."
  @type t :: %__MODULE__{url: String.t() | nil, db: String.t() | nil}

  defstruct url: nil, db: nil

  @doc """
  Build an adapter handle from connection options.

  Captures `:url` and `:db` for inspection but opens no connection (no-op backend).

  ## Examples

      iex> adapter = PrismaticClaude.SessionContext.KuzuDBAdapter.new(url: "http://localhost:8000", db: "g")
      iex> adapter.db
      "g"
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{url: Keyword.get(opts, :url), db: Keyword.get(opts, :db)}
  end

  @doc """
  Execute a graph query against the adapter.

  No-op backend: always returns `{:ok, []}`. The `adapter`, `query` map
  (e.g. `%{cypher: ...}`), and optional `params` are accepted for API
  compatibility but ignored.

  ## Examples

      iex> adapter = PrismaticClaude.SessionContext.KuzuDBAdapter.new([])
      iex> PrismaticClaude.SessionContext.KuzuDBAdapter.query(adapter, %{cypher: "MATCH (n) RETURN n"})
      {:ok, []}
  """
  @spec query(t(), map(), map()) :: {:ok, []}
  def query(_adapter, _query, _params \\ %{}), do: {:ok, []}
end
