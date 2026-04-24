defmodule PrismaticCore.Ingest.Dlq do
  @moduledoc """
  Dead-letter queue for ingest envelopes whose fan-out has exhausted
  `retry_count`.

  See `docs/executive/CONSISTENCY_MODEL.md` §5.5 for the contract; this
  module is the implementation.

  ## Lifecycle

      [outbox, pending, retry_count ≥ max_retries]
          │
          │ Dispatcher calls move_to_dlq/3
          ▼
      [dlq, pending (abandoned_at IS NULL)]
          │
          │  ┌─ operator: mix ingest.dlq.replay --id=N
          │  │  → replay/3 moves back to outbox with retry_count=0
          │  │
          │  └─ operator: mix ingest.dlq.abandon --id=N --reason=...
          │     → abandon/4 marks abandoned_at, keeps row for audit
          ▼
      [dlq, abandoned (abandoned_at IS NOT NULL)]

  All move operations are transactional via `Ecto.Multi`. The outbox ↔
  DLQ invariant is: **exactly one of them holds the row at any time**. The
  only exception is `abandoned` rows, which stay in the DLQ forever (or
  until explicit retention purge).

  ## Repo-agnostic

  Same as `Outbox` — `prismatic_core` cannot depend on `prismatic`, so
  every function takes `opts` with a `:repo` key. Host apps typically
  wire it via `Application.get_env(:prismatic_core, :repo, Prismatic.Repo)`.
  """

  alias Ecto.Multi
  alias PrismaticCore.Ingest.Dlq.Record
  alias PrismaticCore.Ingest.Outbox.Row

  @default_max_retries 20

  @type outbox_row :: %Row{}

  # --- Reading ---

  @doc """
  Maximum retry count before an outbox row moves to the DLQ.

  Callers can override via opts (for tests) or the Dispatcher reads it
  from `Application.get_env(:prismatic_core, __MODULE__, [])[:max_retries]`
  at runtime. Default is 20 (Oban convention).
  """
  @spec max_retries(keyword()) :: pos_integer()
  def max_retries(opts \\ []) do
    Keyword.get(opts, :max_retries) ||
      Keyword.get(
        Application.get_env(:prismatic_core, __MODULE__, []),
        :max_retries,
        @default_max_retries
      )
  end

  @doc """
  Should this outbox row be moved to the DLQ rather than retried?

  Returns true when `retry_count + 1 > max_retries` (i.e., the NEXT retry
  would exceed the cap). Used by the Dispatcher to decide between bumping
  retry_count and moving to DLQ in a single decision.
  """
  @spec exhausted?(outbox_row(), keyword()) :: boolean()
  def exhausted?(%Row{retry_count: current}, opts \\ []) do
    current + 1 > max_retries(opts)
  end

  # --- Moving ---

  @doc """
  Atomically move an outbox row to the DLQ.

  Runs INSERT INTO ingest_outbox_dlq + DELETE FROM ingest_outbox in a
  single transaction via `Ecto.Multi`. Returns `{:ok, dlq_record}` on
  success, `{:error, step, reason, _changes}` on failure.

  ## Parameters
    * `outbox_row` — the row to DLQ; must be a loaded `%Outbox.Row{}`.
    * `reason` — the failure message (typically the outbox row's
      `last_error`).
    * `opts` — `:repo` required.
    * `opts[:handler_results]` — optional override; defaults to the row's
      existing `handler_results`.

  ## Examples

      {:ok, dlq_record} = PrismaticCore.Ingest.Dlq.move_to_dlq(
        outbox_row,
        "handler :postgres exhausted retries",
        repo: Prismatic.Repo
      )
  """
  @spec move_to_dlq(outbox_row(), binary(), keyword()) ::
          {:ok, Record.t()} | {:error, atom(), term(), map()}
  def move_to_dlq(%Row{} = outbox_row, reason, opts) when is_binary(reason) do
    repo = Keyword.fetch!(opts, :repo)
    handler_results = Keyword.get(opts, :handler_results, outbox_row.handler_results)

    dlq_attrs = %{
      envelope_id: outbox_row.envelope_id,
      envelope: outbox_row.envelope,
      kind: outbox_row.kind,
      domain: outbox_row.domain,
      correlation_id: outbox_row.correlation_id,
      schema_version: outbox_row.schema_version,
      original_inserted_at: outbox_row.inserted_at,
      original_retry_count: outbox_row.retry_count,
      original_outbox_id: outbox_row.id,
      dlq_reason: reason,
      handler_results: handler_results
    }

    Multi.new()
    |> Multi.insert(:dlq_record, Record.insert_changeset(%Record{}, dlq_attrs))
    |> Multi.delete(:outbox_delete, outbox_row)
    |> repo.transaction()
    |> case do
      {:ok, %{dlq_record: record}} ->
        emit_telemetry(:new, %{count: 1}, %{
          envelope_id: outbox_row.envelope_id,
          domain: outbox_row.domain,
          dlq_reason: reason
        })

        {:ok, record}

      {:error, _step, _reason, _changes} = error ->
        error
    end
  end

  @doc """
  Atomically replay a DLQ record back into the outbox.

  The DLQ row is DELETEd and a fresh outbox row INSERTed with the same
  envelope, `retry_count = 0`, and no `dispatched_at`. Atomic via
  `Ecto.Multi`.

  Returns `{:ok, outbox_row}` on success, `{:error, reason}` when the DLQ
  record can't be found, is already abandoned, or when the transaction
  fails.
  """
  @spec replay(pos_integer(), keyword()) ::
          {:ok, Row.t()} | {:error, :not_found} | {:error, :abandoned} | {:error, term()}
  def replay(dlq_id, opts) when is_integer(dlq_id) do
    repo = Keyword.fetch!(opts, :repo)

    case repo.get(Record, dlq_id) do
      nil ->
        {:error, :not_found}

      %Record{abandoned_at: %DateTime{}} ->
        {:error, :abandoned}

      %Record{} = dlq_record ->
        do_replay(dlq_record, repo)
    end
  end

  defp do_replay(%Record{} = dlq_record, repo) do
    outbox_attrs = %{
      envelope_id: dlq_record.envelope_id,
      envelope: dlq_record.envelope,
      kind: dlq_record.kind,
      domain: dlq_record.domain,
      correlation_id: dlq_record.correlation_id,
      schema_version: dlq_record.schema_version
    }

    Multi.new()
    |> Multi.insert(:outbox_row, Row.changeset(%Row{}, outbox_attrs))
    |> Multi.delete(:dlq_delete, dlq_record)
    |> repo.transaction()
    |> case do
      {:ok, %{outbox_row: row}} ->
        emit_telemetry(:replayed, %{count: 1}, %{
          envelope_id: dlq_record.envelope_id,
          domain: dlq_record.domain
        })

        {:ok, row}

      {:error, _step, reason, _} ->
        {:error, reason}
    end
  end

  @doc """
  Mark a DLQ record as permanently abandoned.

  Abandoned rows stay in the DLQ table for audit but are filtered out of
  operator queries via `list_pending/1`. They can only be "un-abandoned"
  by direct DB intervention — this is deliberate, to force a deliberate
  decision trail.

  ## Parameters
    * `dlq_id` — the DLQ row id.
    * `reason` — operator's written justification.
    * `actor` — identifier of the operator (email, username, or 'cli').
    * `opts` — `:repo` required.
  """
  @spec abandon(pos_integer(), binary(), binary(), keyword()) ::
          {:ok, Record.t()} | {:error, :not_found} | {:error, Ecto.Changeset.t()}
  def abandon(dlq_id, reason, actor, opts)
      when is_integer(dlq_id) and is_binary(reason) and is_binary(actor) do
    repo = Keyword.fetch!(opts, :repo)

    case repo.get(Record, dlq_id) do
      nil ->
        {:error, :not_found}

      %Record{} = record ->
        now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

        record
        |> Record.abandon_changeset(%{
          abandoned_at: now,
          abandon_reason: reason,
          abandon_actor: actor
        })
        |> repo.update()
        |> case do
          {:ok, updated} ->
            emit_telemetry(:abandoned, %{count: 1}, %{
              envelope_id: updated.envelope_id,
              domain: updated.domain,
              actor: actor
            })

            {:ok, updated}

          error ->
            error
        end
    end
  end

  # --- Listing ---

  @doc """
  List pending (not-yet-abandoned) DLQ records.

  ## Options
    * `:repo`   — required
    * `:domain` — filter to one domain (e.g. `"dd_entity"`)
    * `:kind`   — filter to one kind (`"event" | "action" | "outcome"`)
    * `:limit`  — default 100
  """
  @spec list_pending(keyword()) :: [Record.t()]
  def list_pending(opts) do
    import Ecto.Query

    repo = Keyword.fetch!(opts, :repo)
    limit = Keyword.get(opts, :limit, 100)

    query =
      from(r in Record,
        where: is_nil(r.abandoned_at),
        order_by: [asc: r.moved_to_dlq_at],
        limit: ^limit
      )

    query
    |> maybe_filter(:domain, Keyword.get(opts, :domain))
    |> maybe_filter(:kind, Keyword.get(opts, :kind))
    |> repo.all()
  end

  defp maybe_filter(query, _field, nil), do: query

  defp maybe_filter(query, field, value) when is_binary(value) do
    import Ecto.Query
    from(r in query, where: field(r, ^field) == ^value)
  end

  # --- Telemetry ---

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_core, :ingest, :dlq, event],
      measurements,
      metadata
    )
  end
end
