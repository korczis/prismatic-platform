defmodule PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter do
  @moduledoc """
  Meilisearch-based storage adapter for Prismatic Storage Core.

  Implements trait-based APIs for canonical, storable, queryable, streamable, and transactional operations.
  """

  @behaviour PrismaticStorageCore.Traits.CanonicalStorable
  @behaviour PrismaticStorageCore.Traits.Storable
  @behaviour PrismaticStorageCore.Traits.Queryable
  @behaviour PrismaticStorageCore.Traits.Streamable
  @behaviour PrismaticStorageCore.Traits.Transactional

  alias Req
  require Logger

  defstruct url: nil, api_key: nil, index: nil

  @type t :: %__MODULE__{
          url: String.t(),
          api_key: String.t() | nil,
          index: String.t()
        }

  @doc """
  Initializes a new MeilisearchAdapter with the given options.
  """
  @spec new(term()) :: t()
  def new(opts) do
    %__MODULE__{
      url: Keyword.fetch!(opts, :url),
      api_key: Keyword.get(opts, :api_key),
      index: Keyword.fetch!(opts, :index)
    }
  end

  # CanonicalStorable trait
  @impl true
  @spec batch_operate(term(), term()) :: term()
  def batch_operate(adapter, %{operations: ops}) do
    Enum.map(ops, fn op ->
      case op[:action] do
        :insert -> put(adapter, nil, op[:key], op[:value])
        :update -> update(adapter, op[:key], op[:value])
        :delete -> delete(adapter, nil, op[:key])
        _ -> {:error, :unsupported_operation}
      end
    end)
  end

  def update_relationships(_adapter, _id, _relationships), do: {:error, :not_implemented}

  @impl true
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Stub for CanonicalStorable required callbacks (to silence warnings)

  @impl true
  def get_canonical(_adapter, _key, _opts), do: {:error, :not_implemented}
  @impl true
  def get_versions(_adapter, _key), do: {:error, :not_implemented}
  @impl true
  def migrate_to(_adapter, _target_version), do: {:error, :not_implemented}
  @impl true
  def optimize_cache(_adapter, _opts), do: {:error, :not_implemented}
  @impl true
  def put_canonical(_adapter, _canonical), do: {:error, :not_implemented}
  @impl true
  def query_relationships(_adapter, _spec), do: {:error, :not_implemented}
  @impl true
  def refresh_semantics(_adapter, _opts), do: {:error, :not_implemented}
  @impl true
  def search_semantic(_adapter, _spec), do: {:error, :not_implemented}
  @impl true
  def stream_canonical(_adapter, _opts), do: {:error, :not_implemented}
  @impl true
  def update_relationships(_adapter, _id, _relationships, _opts), do: {:error, :not_implemented}
  @impl true
  def validate_integrity(_adapter, _opts), do: {:error, :not_implemented}

  # Storable trait
  @impl true
  @spec put(term(), term(), term(), term()) :: term()
  def put(adapter, _namespace, key, value) do
    # Handle both maps and structs - extract map data first
    doc_data =
      case value do
        # Struct - convert to map
        %_{} -> Map.from_struct(value)
        # Already a map
        map when is_map(map) -> map
        _ -> raise ArgumentError, "Value must be a map or struct, got: #{inspect(value)}"
      end

    doc = Map.put(doc_data, :id, key)
    Req.post!(meili_url(adapter, "/documents"), json: [doc], headers: meili_headers(adapter))
    {:ok, doc}
  end

  @impl true
  @spec get(term(), term(), term()) :: term()
  def get(adapter, _namespace, key) do
    resp = Req.get!(meili_url(adapter, "/documents/#{key}"), headers: meili_headers(adapter))

    case resp.status do
      200 -> {:ok, hd(resp.body)}
      404 -> {:error, :not_found}
      _ -> {:error, resp.body}
    end
  end

  @impl true
  @spec delete(term(), term(), term()) :: term()
  def delete(adapter, _namespace, key) do
    resp = Req.delete!(meili_url(adapter, "/documents/#{key}"), headers: meili_headers(adapter))

    case resp.status do
      204 -> :ok
      404 -> {:error, :not_found}
      _ -> {:error, resp.body}
    end
  end

  def exists?(adapter, key) do
    case get(adapter, nil, key) do
      {:ok, _} -> true
      _ -> false
    end
  end

  # Queryable trait
  @impl true
  @spec query(term(), term()) :: term()
  def query(adapter, query_spec) do
    params = %{q: query_spec[:q] || "", filter: query_spec[:filter] || nil}

    resp =
      Req.get!(meili_url(adapter, "/search"), params: params, headers: meili_headers(adapter))

    {:ok, resp.body["hits"]}
  end

  @impl true
  @spec count(term(), term()) :: term()
  def count(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    {:ok, length(results)}
  end

  def aggregate(_adapter, _query_spec, _aggregation), do: {:error, :not_implemented}

  # Streamable trait
  @impl true
  @spec stream(term(), term()) :: term()
  def stream(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    Stream.map(results, & &1)
  end

  # Transactional trait
  @impl true
  @spec transaction(term(), term(), term()) :: term()
  def transaction(_adapter, fun, _opts \\ []) do
    fun.()
  end

  @spec rollback(term(), term()) :: term()
  def rollback(_adapter, _reason) do
    {:error, :not_implemented}
  end

  # Add missing update/3 for batch_operate
  @spec update(term(), term(), term()) :: term()
  def update(adapter, key, value) do
    put(adapter, nil, key, value)
  end

  defp meili_url(%__MODULE__{url: url, index: index}, path) do
    "#{url}/indexes/#{index}#{path}"
  end

  defp meili_headers(%__MODULE__{api_key: nil}), do: []
  defp meili_headers(%__MODULE__{api_key: key}), do: [{"Authorization", "Bearer #{key}"}]
end
