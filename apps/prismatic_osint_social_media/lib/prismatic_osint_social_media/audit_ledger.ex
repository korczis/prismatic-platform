defmodule PrismaticOsintSocialMedia.AuditLedger do
  @moduledoc """
  In-memory audit ledger for governed operations: operation results, approvals,
  evidence captures and denials, as recorded by the callers that perform them.

  ## Durability limits

  Entries are held **in memory only**. They do not survive a process restart and
  are not hash-chained to one another, so this ledger is append-only within the
  lifetime of its process rather than tamper-evident across restarts. Durable,
  chained storage is tracked separately; do not describe this module as
  immutable or tamper-evident until that lands.

  Growth is unbounded: every entry is kept for the life of the process, and
  nothing is evicted (dropping audit entries would be worse than the memory).
  A long-running node therefore grows with its audited traffic until the
  durable store replaces this module.

  ## Entries

  `record/2` takes a map with atom or string keys. `operator`, `target` and
  `capability` must be strings or atoms (missing: `"unknown"`) and are stored
  as strings; `authorization_id`, `authority_type` and `approver` are strings,
  atoms or `nil`; `evidence_sha256` is `nil` or 64 lower-case hex characters;
  `verdict` is an atom, `timestamp` a `DateTime`, `result_status` one of
  `#{inspect([:pending, :success, :simulated, :denied, :error])}`, and
  `details` a map. Every string field is at most #{4096} bytes. Anything else
  is `{:error, {:invalid_entry, field}}`; the ledger never crashes on a
  malformed entry.

  ## Entry ids and ambiguous outcomes

  Every entry has an id, fixed *before* it is sent: the `:entry_id` option, or
  a generated `"audit-…"` id. The ledger records an id at most once — a second
  `record/2` with the same id returns the entry already stored — so a retry
  with the same id cannot duplicate an entry. The id is in every result:

    * `{:ok, entry}` — recorded (`entry.id`);
    * `{:error, {:ledger_unavailable, id}}` — the ledger was not running, or
      died while handling the call: nothing was written;
    * `{:error, {:ledger_timeout, id}}` — the ledger did not answer within the
      `:timeout`. The outcome is **unknown**: the request may still be written
      later. Resolve it with `lookup/1`, or retry with the same `:entry_id`.

  ## Fail-closed contract

  `record/2` never reports `{:ok, entry}` for a write that did not happen: an
  unavailable ledger or a timeout is an error (see above), so a governed
  operation cannot proceed believing it had been audited.

  `query_entries/1` likewise returns `{:error, :ledger_unavailable}` rather than
  an empty list, so callers cannot mistake "cannot read the ledger" for
  "the ledger is empty". A caller is never crashed by an unavailable ledger:
  calls use `:gen_server.send_request/2` and `receive_response/2`, which return
  an error instead of exiting.
  """

  use GenServer

  alias PrismaticOsintSocialMedia.Attrs

  require Logger

  @result_statuses [:pending, :success, :simulated, :denied, :error]
  @filters [:target, :authorization_id, :operator, :capability]
  @default_timeout 5_000

  @enforce_keys [:id, :operator, :target, :capability, :verdict, :timestamp]
  defstruct [
    :id,
    :operator,
    :target,
    :capability,
    :verdict,
    :timestamp,
    authorization_id: nil,
    authority_type: nil,
    approver: nil,
    result_status: :pending,
    evidence_sha256: nil,
    details: %{}
  ]

  @type entry :: %__MODULE__{
          id: String.t(),
          operator: String.t(),
          target: String.t(),
          capability: String.t(),
          verdict: atom(),
          timestamp: DateTime.t(),
          authorization_id: String.t() | nil,
          authority_type: atom() | nil,
          approver: String.t() | nil,
          result_status: :pending | :success | :simulated | :denied | :error,
          evidence_sha256: String.t() | nil,
          details: map()
        }

  @doc """
  Starts the audit ledger GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records an audit entry synchronously; see "Entries" for what is accepted.
  Option: `:timeout` (ms, default 5000).
  """
  @spec record(term(), keyword()) ::
          {:ok, entry()}
          | {:error,
             {:ledger_unavailable, String.t()}
             | {:ledger_timeout, String.t()}
             | {:entry_conflict, String.t()}
             | {:invalid_entry, atom()}}
  def record(attrs, opts \\ [])

  def record(attrs, opts) when is_map(attrs) and not is_struct(attrs) and is_list(opts) do
    with {:ok, id} <- entry_id(opts),
         {:ok, entry} <- build_entry(attrs, id) do
      case call({:record, entry}, opts) do
        {:ok, reply} ->
          reply

        failure ->
          Logger.error("[AUDIT] Ledger #{failure} for #{id}; not reporting a write")

          :telemetry.execute(
            [:prismatic_osint_social_media, :audit, :unavailable],
            %{count: 1},
            %{capability: entry.capability, verdict: entry.verdict, outcome: failure}
          )

          {:error, {ledger_error(failure), id}}
      end
    end
  end

  def record(_attrs, _opts), do: {:error, {:invalid_entry, :attrs}}

  defp ledger_error(:timeout), do: :ledger_timeout
  defp ledger_error(:unavailable), do: :ledger_unavailable

  @doc """
  The entry recorded under `entry_id`: `{:ok, entry}`, `:not_found`, or
  `{:error, :ledger_unavailable}`. Resolves a `{:ledger_timeout, id}` outcome.
  """
  @spec lookup(String.t(), keyword()) ::
          {:ok, entry()} | :not_found | {:error, :ledger_unavailable | :invalid_entry_id}
  def lookup(entry_id, opts \\ [])

  def lookup(entry_id, opts) when is_binary(entry_id) and is_list(opts) do
    lookup_valid(entry_id, Keyword.get(opts, :timeout, @default_timeout), opts)
  end

  def lookup(_entry_id, _opts), do: {:error, :invalid_entry_id}

  defp lookup_valid(_entry_id, timeout, _opts) when not (is_integer(timeout) and timeout >= 0),
    do: {:error, :invalid_entry_id}

  defp lookup_valid(entry_id, _timeout, opts) do
    case call({:lookup, entry_id}, opts) do
      {:ok, reply} -> reply
      _failure -> {:error, :ledger_unavailable}
    end
  end

  @doc """
  Retrieves recorded entries, newest first.

  Options:

    * `:limit` — a non-negative integer, or `:infinity` for all matches.
      Defaults to 100.
    * `:target`, `:authorization_id`, `:operator`, `:capability` — filters; a
      string or an atom, compared as a string (`target: :foo` matches a stored
      `"foo"`).
    * `:timeout` — ms to wait for the ledger (default 5000).

  Filtering is applied **before** the limit, so a caller asking for one
  engagement's entries cannot have them silently displaced by unrelated traffic.
  A malformed option is `{:error, {:invalid_query, option}}`.
  """
  @spec query_entries(keyword()) ::
          list(entry()) | {:error, :ledger_unavailable | {:invalid_query, atom()}}
  def query_entries(opts \\ []) do
    with :ok <- validate_query(opts) do
      case call({:query, opts}, opts) do
        {:ok, entries} ->
          entries

        _failure ->
          Logger.error("[AUDIT] Ledger unavailable; refusing to report an empty result set")
          {:error, :ledger_unavailable}
      end
    end
  end

  # A call that reports an unavailable ledger instead of exiting the caller.
  defp call(message, opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case Process.whereis(__MODULE__) do
      nil ->
        :unavailable

      pid ->
        request = :gen_server.send_request(pid, message)

        # receive_response/2, not wait_response/2: on a timeout it abandons the
        # request (the reply alias is deactivated and the monitor removed), so a
        # late reply never reaches the caller's mailbox. The "a timed-out write"
        # test asserts exactly that with refute_received.
        case :gen_server.receive_response(request, timeout) do
          {:reply, reply} -> {:ok, reply}
          # The server died handling it: in-memory state went with it.
          {:error, _reason} -> :unavailable
          # Outcome unknown: the request may still be handled.
          :timeout -> :timeout
        end
    end
  end

  defp entry_id(opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case Keyword.get(opts, :entry_id) do
      _id when not (is_integer(timeout) and timeout >= 0) -> {:error, {:invalid_entry, :timeout}}
      nil -> {:ok, "audit-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))}
      id when is_binary(id) and id != "" and byte_size(id) <= 128 -> {:ok, id}
      _other -> {:error, {:invalid_entry, :entry_id}}
    end
  end

  defp build_entry(attrs, id) do
    fields = %{
      operator: Attrs.fetch(attrs, :operator, "unknown"),
      target: Attrs.fetch(attrs, :target, "unknown"),
      capability: Attrs.fetch(attrs, :capability, "unknown"),
      verdict: Attrs.fetch(attrs, :verdict, :unknown),
      timestamp: Attrs.fetch(attrs, :timestamp, DateTime.utc_now()),
      result_status: Attrs.fetch(attrs, :result_status, :pending),
      details: Attrs.fetch(attrs, :details, %{})
    }

    with :ok <- text(fields, :operator),
         :ok <- text(fields, :target),
         :ok <- text(fields, :capability),
         :ok <- check(fields, :verdict, is_atom(fields.verdict)),
         :ok <- check(fields, :timestamp, match?(%DateTime{}, fields.timestamp)),
         :ok <- check(fields, :result_status, fields.result_status in @result_statuses),
         :ok <- check(fields, :details, is_map(fields.details)),
         :ok <- optional_text(attrs, :authorization_id),
         :ok <- optional_text(attrs, :authority_type),
         :ok <- optional_text(attrs, :approver),
         :ok <- sha256(attrs) do
      {:ok,
       %__MODULE__{
         id: id,
         operator: to_string(fields.operator),
         target: to_string(fields.target),
         capability: to_string(fields.capability),
         verdict: fields.verdict,
         timestamp: fields.timestamp,
         authorization_id: optional_string(Attrs.fetch(attrs, :authorization_id)),
         authority_type: Attrs.fetch(attrs, :authority_type),
         approver: optional_string(Attrs.fetch(attrs, :approver)),
         result_status: fields.result_status,
         evidence_sha256: Attrs.fetch(attrs, :evidence_sha256),
         details: fields.details
       }}
    end
  end

  @max_text_bytes 4096

  defp text(fields, field) do
    value = Map.fetch!(fields, field)
    check(fields, field, text?(value))
  end

  defp optional_text(attrs, field) do
    value = Attrs.fetch(attrs, field)
    check(attrs, field, is_nil(value) or text?(value))
  end

  defp text?(value) when is_binary(value), do: byte_size(value) <= @max_text_bytes
  defp text?(value), do: is_atom(value) and not is_nil(value)

  defp sha256(attrs) do
    value = Attrs.fetch(attrs, :evidence_sha256)
    check(attrs, :evidence_sha256, is_nil(value) or hex64?(value))
  end

  defp hex64?(value) when is_binary(value) and byte_size(value) == 64,
    do: value =~ ~r/\A[0-9a-f]{64}\z/

  defp hex64?(_value), do: false

  defp optional_string(nil), do: nil
  defp optional_string(value), do: to_string(value)

  defp check(_fields, _field, true), do: :ok
  defp check(_fields, field, false), do: {:error, {:invalid_entry, field}}

  defp validate_query(opts) when is_list(opts) do
    limit = Keyword.get(opts, :limit, 100)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    cond do
      not Keyword.keyword?(opts) ->
        {:error, {:invalid_query, :opts}}

      not (limit == :infinity or (is_integer(limit) and limit >= 0)) ->
        {:error, {:invalid_query, :limit}}

      not (is_integer(timeout) and timeout >= 0) ->
        {:error, {:invalid_query, :timeout}}

      bad = Enum.find(@filters, &(not (is_nil(opts[&1]) or text?(opts[&1])))) ->
        {:error, {:invalid_query, bad}}

      true ->
        :ok
    end
  end

  defp validate_query(_opts), do: {:error, {:invalid_query, :opts}}

  ## GenServer Callbacks

  defp same_content?(a, b),
    do: Map.drop(Map.from_struct(a), [:timestamp]) == Map.drop(Map.from_struct(b), [:timestamp])

  @impl true
  def init(_opts) do
    {:ok, %{entries: [], by_id: %{}, count: 0}}
  end

  @impl true
  def handle_call({:record, entry}, _from, state) do
    case Map.fetch(state.by_id, entry.id) do
      # Idempotent for a retry of the same entry: an id already recorded with the
      # same content is not recorded again. The timestamp is not compared, because
      # a retry after a timeout builds the entry again at a later moment.
      {:ok, existing} ->
        if same_content?(existing, entry) do
          {:reply, {:ok, existing}, state}
        else
          # The id is taken by a different entry. Reporting {:ok, existing} would
          # tell the caller its entry was recorded when it was not.
          {:reply, {:error, {:entry_conflict, entry.id}}, state}
        end

      :error ->
        :telemetry.execute(
          [:prismatic_osint_social_media, :audit, :record],
          %{count: 1},
          %{capability: entry.capability, verdict: entry.verdict}
        )

        {:reply, {:ok, entry},
         %{
           state
           | entries: [entry | state.entries],
             by_id: Map.put(state.by_id, entry.id, entry),
             count: state.count + 1
         }}
    end
  end

  def handle_call({:lookup, id}, _from, state) do
    case Map.fetch(state.by_id, id) do
      {:ok, entry} -> {:reply, {:ok, entry}, state}
      :error -> {:reply, :not_found, state}
    end
  end

  def handle_call({:query, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)

    filters =
      @filters
      |> Enum.reject(&is_nil(opts[&1]))
      |> Enum.map(&{&1, to_string(opts[&1])})

    filtered =
      Enum.filter(state.entries, fn entry ->
        Enum.all?(filters, fn {field, value} -> Map.fetch!(entry, field) == value end)
      end)

    limited = if limit == :infinity, do: filtered, else: Enum.take(filtered, limit)

    {:reply, limited, state}
  end
end
