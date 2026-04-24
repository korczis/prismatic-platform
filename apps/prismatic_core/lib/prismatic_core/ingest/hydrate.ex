defmodule PrismaticCore.Ingest.Hydrate do
  @moduledoc """
  Hydrate a JSONB-serialized envelope (as stored in `ingest_outbox.envelope`)
  back into a `%PrismaticCore.Ingest.Envelope{}` struct.

  The outbox serializer (`PrismaticCore.Ingest.Outbox.to_attrs/1`) stringifies
  atoms at the write boundary because Postgres JSONB cannot round-trip atoms.
  This module reverses that at the read boundary.

  Atom round-trip uses `String.to_existing_atom/1` (ZERO-compliant) so a
  misspelled or deleted domain/kind/source-system never creates a new atom
  at runtime. When a required atom does not exist in the VM, `hydrate/1`
  returns `{:error, {:unknown_atom, field, value}}` — the Dispatcher treats
  this as a hard failure for the envelope and routes it to the DLQ in a
  later phase.
  """

  alias PrismaticCore.Ingest.Envelope

  @type hydrate_error ::
          {:error, {:unknown_atom, atom(), binary()}}
          | {:error, {:invalid_shape, atom()}}
          | {:error, {:invalid_datetime, atom(), binary()}}

  @doc """
  Hydrate a decoded JSONB map (the `envelope` column of an outbox row) into
  an `Envelope` struct.

  ## Examples

      iex> jsonb = %{
      ...>   "id" => "env_abc",
      ...>   "kind" => "event",
      ...>   "domain" => "dd_entity",
      ...>   "source" => %{"system" => "czech_ares", "key" => "12345678"},
      ...>   "occurred_at" => "2026-04-24T12:00:00.000000Z",
      ...>   "payload" => %{"name" => "Acme"},
      ...>   "graph" => nil,
      ...>   "index" => nil,
      ...>   "schema_version" => 1
      ...> }
      iex> {:ok, env} = PrismaticCore.Ingest.Hydrate.from_jsonb(jsonb)
      iex> env.kind
      :event
      iex> env.source.system
      :czech_ares
  """
  @spec from_jsonb(map()) :: {:ok, Envelope.t()} | hydrate_error()
  def from_jsonb(jsonb) when is_map(jsonb) do
    with {:ok, kind} <- atomize(Map.get(jsonb, "kind"), :kind),
         {:ok, domain} <- atomize(Map.get(jsonb, "domain"), :domain),
         {:ok, source} <- hydrate_source(Map.get(jsonb, "source")),
         {:ok, occurred_at} <- hydrate_datetime(Map.get(jsonb, "occurred_at"), :occurred_at) do
      envelope = %Envelope{
        id: Map.fetch!(jsonb, "id"),
        correlation_id: Map.get(jsonb, "correlation_id"),
        kind: kind,
        domain: domain,
        source: source,
        occurred_at: occurred_at,
        payload: Map.get(jsonb, "payload", %{}),
        graph: Map.get(jsonb, "graph"),
        index: Map.get(jsonb, "index"),
        schema_version: Map.get(jsonb, "schema_version", 1),
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:microsecond)
      }

      {:ok, envelope}
    end
  end

  def from_jsonb(_), do: {:error, {:invalid_shape, :envelope}}

  # --- internals ---

  defp hydrate_source(%{"system" => system, "key" => key} = raw)
       when is_binary(system) and is_binary(key) do
    with {:ok, system_atom} <- atomize(system, :source_system) do
      base = %{system: system_atom, key: key}

      case Map.get(raw, "fetched_at") do
        nil ->
          {:ok, base}

        iso when is_binary(iso) ->
          case hydrate_datetime(iso, :fetched_at) do
            {:ok, dt} -> {:ok, Map.put(base, :fetched_at, dt)}
            error -> error
          end
      end
    end
  end

  defp hydrate_source(_), do: {:error, {:invalid_shape, :source}}

  defp atomize(value, field) when is_binary(value) do
    {:ok, String.to_existing_atom(value)}
  rescue
    ArgumentError -> {:error, {:unknown_atom, field, value}}
  end

  defp atomize(_, field), do: {:error, {:invalid_shape, field}}

  defp hydrate_datetime(iso, field) when is_binary(iso) do
    case DateTime.from_iso8601(iso) do
      {:ok, dt, _} -> {:ok, dt}
      _ -> {:error, {:invalid_datetime, field, iso}}
    end
  end

  defp hydrate_datetime(_, field), do: {:error, {:invalid_datetime, field, nil}}
end
