defmodule Prismatic.Observability.LoggerHandler do
  @moduledoc """
  Erlang `:logger` handler that bridges every Logger event into the
  Prismatic Observability substrate.

  Pipeline (per audit §Phase 2):

      Logger event
        → EventNormalizer  (metadata enrichment + redaction + fingerprint)
        → Writer.enqueue   (batched Postgres persistence + PubSub)
        → FileSink.write   (dev filesystem multiplex)

  This handler is **additive** — the standard `:default` `:logger`
  handler keeps writing to stdout/stderr. We attach as a separate
  handler with id `:prismatic_observability`.

  ## Why a `:logger` handler and not a `Logger.Backend`?

  Elixir 1.15+ deprecated `Logger.Backend` in favor of OTP `:logger`
  handlers. The platform already uses `:gen_event`-style backends in
  legacy code, but this new sink is built on the supported API.

  ## Failure isolation

  Every internal step is wrapped in `try/rescue + try/catch`. A bug
  in normalization MUST NOT cause Logger to start losing every
  message; we degrade silently and bump an internal counter via
  `:persistent_term`.
  """

  alias Prismatic.Observability.EventNormalizer
  alias Prismatic.Observability.FileSink
  alias Prismatic.Observability.Sampler
  alias Prismatic.Observability.Writer

  @handler_id :prismatic_observability

  @doc """
  Attach the handler to OTP `:logger`. Idempotent — if already
  attached, does nothing. Called from `Prismatic.Application.start/2`
  after the Writer GenServer is up.
  """
  @spec attach(keyword()) :: :ok
  def attach(opts \\ []) do
    case :logger.add_handler(@handler_id, __MODULE__, %{
           level: Keyword.get(opts, :level, :info),
           config: %{}
         }) do
      :ok -> :ok
      {:error, {:already_exist, _}} -> :ok
      {:error, reason} ->
        :logger.error("[observability.handler] attach failed: ~p", [reason])
        :ok
    end
  end

  @doc "Detach the handler. Test helper."
  @spec detach() :: :ok
  def detach do
    case :logger.remove_handler(@handler_id) do
      :ok -> :ok
      {:error, {:not_found, _}} -> :ok
      {:error, _} -> :ok
    end
  end

  @doc """
  `:logger` handler callback. Called for every log event the
  configured filter accepts.
  """
  def log(%{level: level, msg: msg, meta: meta} = _event, _config) do
    try do
      message = render_msg(msg, meta)
      timestamp = build_timestamp(meta)
      metadata = Map.to_list(Map.delete(meta, :time))

      log_event = EventNormalizer.normalize(level, message, timestamp, metadata)

      if Sampler.should_persist?(log_event) do
        # Persist + PubSub fanout.
        _ = Writer.enqueue(log_event)

        # Dev filesystem multiplex.
        _ = FileSink.write(log_event)
      end

      :ok
    rescue
      e ->
        bump_failure(:rescue, e)
        :ok
    catch
      kind, reason ->
        bump_failure(kind, reason)
        :ok
    end
  end

  def log(_event, _config), do: :ok

  # ---- private

  defp render_msg({:string, chardata}, _meta), do: IO.chardata_to_string(chardata)
  defp render_msg({:report, %{label: label, report: report}}, _meta) when is_atom(label),
    do: "#{label}: #{inspect(report, limit: 50, printable_limit: 1024)}"

  defp render_msg({:report, report}, _meta) when is_map(report) or is_list(report) do
    inspect(report, limit: 50, printable_limit: 1024)
  end

  defp render_msg({format, args}, _meta) when is_list(format) or is_binary(format) do
    try do
      :io_lib.format(format, args) |> IO.chardata_to_string()
    rescue
      _ -> inspect({format, args}, limit: 20)
    end
  end

  defp render_msg(other, _meta), do: inspect(other, limit: 20)

  defp build_timestamp(meta) do
    case Map.get(meta, :time) do
      nil ->
        DateTime.utc_now()

      microseconds when is_integer(microseconds) ->
        case DateTime.from_unix(microseconds, :microsecond) do
          {:ok, dt} -> dt
          _ -> DateTime.utc_now()
        end

      %DateTime{} = dt ->
        dt

      _ ->
        DateTime.utc_now()
    end
  end

  defp bump_failure(_kind, _reason) do
    counter = :persistent_term.get({__MODULE__, :failures}, 0)
    :persistent_term.put({__MODULE__, :failures}, counter + 1)
    :ok
  rescue
    _ -> :ok
  end

  @doc "Total observability handler internal failures since boot."
  @spec failure_count() :: non_neg_integer()
  def failure_count, do: :persistent_term.get({__MODULE__, :failures}, 0)
end
