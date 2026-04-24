defmodule PrismaticCore.Ingest.Outbox do
  @moduledoc """
  The outbox layer — one half of the Phase 2 durability contract.

  Domain code calls this module to persist an envelope into the `ingest_outbox`
  table **inside the same transaction** as the domain write. That single
  co-commit is the only primitive that makes "at-least-once to derived stores"
  a real guarantee.

  This module is Repo-agnostic by design: `prismatic_core` cannot depend on
  `prismatic` (that would be a circular dep since `prismatic` depends on
  `prismatic_core`). The primary API therefore returns a changeset the caller
  composes into its own `Ecto.Multi`:

      Ecto.Multi.new()
      |> Ecto.Multi.insert(:entity, entity_changeset)
      |> PrismaticCore.Ingest.Outbox.enqueue_in_multi(:outbox_row, envelope)
      |> Prismatic.Repo.transaction()

  For bootstrap / backfill / test paths that do not already own a Multi, a
  standalone `enqueue/2` takes an explicit `:repo` module.

  The row struct (`PrismaticCore.Ingest.Outbox.Row`) mirrors the table shape
  from the migration in `apps/prismatic/priv/repo/migrations/
  20260424210636_create_ingest_outbox.exs`. See `CONSISTENCY_MODEL.md` §3 for
  field semantics.
  """

  alias Ecto.Multi
  alias PrismaticCore.Ingest.Envelope
  alias PrismaticCore.Ingest.Outbox.Row

  @doc """
  Build the changeset for inserting `envelope` into the outbox.

  Does not touch a repo — the caller decides when to insert. Used as the
  building block for both `enqueue_in_multi/3` and `enqueue/2`.

  ## Examples

      iex> env = PrismaticCore.Ingest.Envelope.new!(%{
      ...>   kind: :event,
      ...>   domain: :dd_entity,
      ...>   source: %{system: :czech_ares, key: "12345678"},
      ...>   payload: %{name: "Acme"}
      ...> })
      iex> cs = PrismaticCore.Ingest.Outbox.changeset(env)
      iex> cs.valid?
      true
  """
  @spec changeset(Envelope.t()) :: Ecto.Changeset.t()
  def changeset(%Envelope{} = envelope) do
    Row.changeset(%Row{}, to_attrs(envelope))
  end

  @doc """
  Compose the outbox insert into an existing `Ecto.Multi`.

  This is the primary API for domain code. Call it as the final step of the
  Multi that writes the domain record — the outbox row will commit or roll back
  with the rest of the transaction, which is the whole reason the outbox
  pattern works.

  ## Parameters
    * `multi` — an `Ecto.Multi` holding the domain writes
    * `name` — the key under which to register the outbox step (must be unique
      within the Multi)
    * `envelope` — the envelope to persist

  ## Examples

      Ecto.Multi.new()
      |> Ecto.Multi.insert(:entity, EntityRecord.changeset(attrs))
      |> PrismaticCore.Ingest.Outbox.enqueue_in_multi(:outbox, envelope)
      |> Prismatic.Repo.transaction()
  """
  @spec enqueue_in_multi(Multi.t(), Multi.name(), Envelope.t()) :: Multi.t()
  def enqueue_in_multi(%Multi{} = multi, name, %Envelope{} = envelope) do
    Multi.insert(multi, name, changeset(envelope))
  end

  @doc """
  Standalone enqueue — insert `envelope` into the outbox via the given repo.

  Use this for bootstrap, backfill, or tests where there is no surrounding
  `Ecto.Multi`. In the hot path, prefer `enqueue_in_multi/3` so the outbox
  write is transactional with the domain write.

  ## Options
    * `:repo` — required. The module that responds to `insert/1` with the
      `{:ok, struct} | {:error, changeset}` Ecto contract.

  ## Examples

      {:ok, row} = PrismaticCore.Ingest.Outbox.enqueue(envelope, repo: Prismatic.Repo)
  """
  @spec enqueue(Envelope.t(), keyword()) :: {:ok, Row.t()} | {:error, Ecto.Changeset.t()}
  def enqueue(%Envelope{} = envelope, opts) do
    repo = Keyword.fetch!(opts, :repo)
    envelope |> changeset() |> repo.insert()
  end

  @doc """
  Serialise an envelope into attrs suitable for the `Row` changeset.

  Exposed for callers who want to build the row struct directly (e.g. for
  testing or `Repo.insert_all` batches). Domain code should not normally need
  this — use `changeset/1` or `enqueue_in_multi/3`.
  """
  @spec to_attrs(Envelope.t()) :: map()
  def to_attrs(%Envelope{} = envelope) do
    %{
      envelope_id: envelope.id,
      envelope: envelope_as_jsonb(envelope),
      kind: Atom.to_string(envelope.kind),
      domain: Atom.to_string(envelope.domain),
      correlation_id: envelope.correlation_id,
      schema_version: envelope.schema_version
      # inserted_at is set by Postgres (default NOW()) so ordering matches
      # commit time, not changeset-build time.
    }
  end

  # The envelope's source.system is an atom; JSONB can't round-trip atoms
  # safely. Everything atom-valued gets stringified at the boundary (keys and
  # atom values in graph/index specs); the Dispatcher reverses this via an
  # allowlisted atomize step when hydrating.
  defp envelope_as_jsonb(%Envelope{} = envelope) do
    %{
      "id" => envelope.id,
      "correlation_id" => envelope.correlation_id,
      "kind" => Atom.to_string(envelope.kind),
      "domain" => Atom.to_string(envelope.domain),
      "source" => source_as_jsonb(envelope.source),
      "occurred_at" => DateTime.to_iso8601(envelope.occurred_at),
      "payload" => stringify_keys(envelope.payload),
      "graph" => stringify_keys(envelope.graph),
      "index" => stringify_keys(envelope.index),
      "schema_version" => envelope.schema_version
    }
  end

  defp source_as_jsonb(%{system: system, key: key} = source) do
    base = %{"system" => Atom.to_string(system), "key" => key}

    case Map.get(source, :fetched_at) do
      %DateTime{} = dt -> Map.put(base, "fetched_at", DateTime.to_iso8601(dt))
      _ -> base
    end
  end

  # Recursive deep-stringify: JSONB round-trips lose atom-key identity, so we
  # normalise at the boundary. Atom values in keys become strings; non-key
  # atoms (e.g. `:critical` severity in a payload) are preserved as strings
  # because Postgres JSONB can't represent atoms at all.
  defp stringify_keys(nil), do: nil

  defp stringify_keys(%DateTime{} = dt), do: DateTime.to_iso8601(dt)

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {stringify_key(k), stringify_keys(v)} end)
  end

  defp stringify_keys(list) when is_list(list), do: Enum.map(list, &stringify_keys/1)

  defp stringify_keys(atom) when is_atom(atom) and not is_boolean(atom) and not is_nil(atom) do
    Atom.to_string(atom)
  end

  defp stringify_keys(other), do: other

  defp stringify_key(k) when is_atom(k), do: Atom.to_string(k)
  defp stringify_key(k) when is_binary(k), do: k
end
