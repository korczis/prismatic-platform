defmodule PrismaticCore.Ingest.Envelope do
  @moduledoc """
  Canonical ingest envelope — the contract between domain code and the unified triad fan-out.

  An envelope carries enough information to persist a record into PostgreSQL (truth),
  register graph nodes/edges in Kuzu (relations), and index a searchable document in
  Meilisearch (retrieval) — without any of those three stores knowing about each other.

  The envelope is the coordination layer. Domain code produces it; `PrismaticCore.Ingest.Fanout`
  consumes it.

  ## Idempotency

  The `:id` field is a deterministic hash of `(kind, domain, source_system, source_key,
  schema_version)`. The same domain input always produces the same envelope ID, so every
  downstream store upserts safely on retry. Callers should not generate their own IDs —
  use `new/1`, which computes the ID for you.

  ## Graph and index are optional

  An envelope without a `:graph` field skips the Kuzu write. An envelope without an `:index`
  field skips the Meilisearch write. The PostgreSQL write is mandatory: truth must persist.

  ## Shape

      %PrismaticCore.Ingest.Envelope{
        id: "env_sha256_...",
        correlation_id: "corr_...",
        kind: :event | :action | :outcome,
        domain: :dd_entity,
        source: %{system: :czech_ares, key: "12345678", fetched_at: ~U[...]},
        occurred_at: ~U[...],
        payload: %{...},
        graph: %{node: %{...}, edges: [...]} | nil,
        index: %{index: "dd-entities", document: %{...}} | nil,
        schema_version: 1,
        inserted_at: ~U[...]
      }
  """

  @type kind :: :event | :action | :outcome

  @type source :: %{
          required(:system) => atom(),
          required(:key) => binary(),
          optional(:fetched_at) => DateTime.t(),
          optional(atom()) => term()
        }

  @type graph_spec :: %{
          required(:node) => %{
            required(:table) => binary(),
            required(:id) => binary(),
            optional(:props) => map()
          },
          optional(:edges) => [
            %{
              required(:type) => binary(),
              required(:to) => binary(),
              optional(:props) => map()
            }
          ]
        }

  @type index_spec :: %{
          required(:index) => binary(),
          required(:document) => map()
        }

  @type t :: %__MODULE__{
          id: binary(),
          correlation_id: binary() | nil,
          kind: kind(),
          domain: atom(),
          source: source(),
          occurred_at: DateTime.t(),
          payload: map(),
          graph: graph_spec() | nil,
          index: index_spec() | nil,
          schema_version: pos_integer(),
          inserted_at: DateTime.t()
        }

  @enforce_keys [:id, :kind, :domain, :source, :occurred_at, :payload, :schema_version, :inserted_at]
  defstruct [
    :id,
    :correlation_id,
    :kind,
    :domain,
    :source,
    :occurred_at,
    :payload,
    :graph,
    :index,
    :schema_version,
    :inserted_at
  ]

  @valid_kinds [:event, :action, :outcome]

  @doc """
  Build a new envelope from a map of required + optional fields.

  Computes the deterministic `:id` and sets `:inserted_at` to `DateTime.utc_now/1` truncated
  to microsecond precision.

  ## Required keys
    * `:kind` — one of `:event`, `:action`, `:outcome`
    * `:domain` — atom namespace, e.g. `:dd_entity`
    * `:source` — map with `:system` atom and `:key` binary
    * `:payload` — canonical domain record (map)

  ## Optional keys
    * `:correlation_id` — propagates across related envelopes, defaults to `nil`
    * `:occurred_at` — defaults to `DateTime.utc_now/1`
    * `:graph` — Kuzu node/edge spec, defaults to `nil` (skip graph write)
    * `:index` — Meilisearch doc spec, defaults to `nil` (skip index write)
    * `:schema_version` — defaults to `1`

  ## Returns
    * `{:ok, envelope}` on success
    * `{:error, {:invalid, reason}}` on validation failure

  ## Examples

      iex> {:ok, env} = PrismaticCore.Ingest.Envelope.new(%{
      ...>   kind: :event,
      ...>   domain: :dd_entity,
      ...>   source: %{system: :czech_ares, key: "12345678"},
      ...>   payload: %{name: "Acme s.r.o."}
      ...> })
      iex> env.kind
      :event
      iex> env.domain
      :dd_entity
      iex> is_binary(env.id)
      true
  """
  @spec new(map()) :: {:ok, t()} | {:error, {:invalid, atom()}}
  def new(attrs) when is_map(attrs) do
    with :ok <- validate_required(attrs),
         :ok <- validate_kind(attrs.kind),
         :ok <- validate_domain(attrs.domain),
         :ok <- validate_source(attrs.source),
         :ok <- validate_payload(attrs.payload),
         :ok <- validate_optional(attrs) do
      schema_version = Map.get(attrs, :schema_version, 1)
      occurred_at = Map.get(attrs, :occurred_at, utc_now())

      envelope = %__MODULE__{
        id: compute_id(attrs.kind, attrs.domain, attrs.source, schema_version),
        correlation_id: Map.get(attrs, :correlation_id),
        kind: attrs.kind,
        domain: attrs.domain,
        source: attrs.source,
        occurred_at: occurred_at,
        payload: attrs.payload,
        graph: Map.get(attrs, :graph),
        index: Map.get(attrs, :index),
        schema_version: schema_version,
        inserted_at: utc_now()
      }

      {:ok, envelope}
    end
  end

  @doc """
  Like `new/1` but raises on validation failure. Use only when the caller has already
  guaranteed well-formed input.
  """
  @spec new!(map()) :: t()
  def new!(attrs) do
    case new(attrs) do
      {:ok, envelope} -> envelope
      {:error, reason} -> raise ArgumentError, "invalid envelope: #{inspect(reason)}"
    end
  end

  @doc """
  Returns `true` when the envelope carries a Kuzu spec.
  """
  @spec has_graph?(t()) :: boolean()
  def has_graph?(%__MODULE__{graph: nil}), do: false
  def has_graph?(%__MODULE__{graph: %{}}), do: true

  @doc """
  Returns `true` when the envelope carries a Meilisearch spec.
  """
  @spec has_index?(t()) :: boolean()
  def has_index?(%__MODULE__{index: nil}), do: false
  def has_index?(%__MODULE__{index: %{}}), do: true

  # --- validation ---

  defp validate_required(attrs) do
    required = [:kind, :domain, :source, :payload]

    case Enum.find(required, fn key -> not Map.has_key?(attrs, key) end) do
      nil -> :ok
      missing -> {:error, {:invalid, {:missing_key, missing}}}
    end
  end

  defp validate_kind(kind) when kind in @valid_kinds, do: :ok
  defp validate_kind(_), do: {:error, {:invalid, :kind}}

  defp validate_domain(domain) when is_atom(domain) and not is_nil(domain), do: :ok
  defp validate_domain(_), do: {:error, {:invalid, :domain}}

  defp validate_source(%{system: system, key: key})
       when is_atom(system) and is_binary(key) and byte_size(key) > 0,
       do: :ok

  defp validate_source(_), do: {:error, {:invalid, :source}}

  defp validate_payload(payload) when is_map(payload), do: :ok
  defp validate_payload(_), do: {:error, {:invalid, :payload}}

  defp validate_optional(attrs) do
    with :ok <- validate_schema_version(Map.get(attrs, :schema_version, 1)),
         :ok <- validate_graph(Map.get(attrs, :graph)),
         :ok <- validate_index(Map.get(attrs, :index)),
         :ok <- validate_occurred_at(Map.get(attrs, :occurred_at)) do
      :ok
    end
  end

  defp validate_schema_version(v) when is_integer(v) and v >= 1, do: :ok
  defp validate_schema_version(_), do: {:error, {:invalid, :schema_version}}

  defp validate_graph(nil), do: :ok

  defp validate_graph(%{node: %{table: t, id: i}}) when is_binary(t) and is_binary(i), do: :ok
  defp validate_graph(_), do: {:error, {:invalid, :graph}}

  defp validate_index(nil), do: :ok
  defp validate_index(%{index: i, document: %{}}) when is_binary(i), do: :ok
  defp validate_index(_), do: {:error, {:invalid, :index}}

  defp validate_occurred_at(nil), do: :ok
  defp validate_occurred_at(%DateTime{}), do: :ok
  defp validate_occurred_at(_), do: {:error, {:invalid, :occurred_at}}

  # --- deterministic id ---

  defp compute_id(kind, domain, %{system: system, key: key}, schema_version) do
    # Hash over the tuple that defines envelope identity. Any two envelopes with the same
    # (kind, domain, source.system, source.key, schema_version) share an ID and are treated
    # as the same record by every downstream store.
    material =
      [
        Atom.to_string(kind),
        Atom.to_string(domain),
        Atom.to_string(system),
        key,
        Integer.to_string(schema_version)
      ]
      |> Enum.join("|")

    hash =
      :crypto.hash(:sha256, material)
      |> Base.encode16(case: :lower)
      |> binary_part(0, 32)

    "env_" <> hash
  end

  defp utc_now, do: DateTime.utc_now() |> DateTime.truncate(:microsecond)
end
