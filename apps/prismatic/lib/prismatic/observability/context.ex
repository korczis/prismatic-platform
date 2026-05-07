defmodule Prismatic.Observability.Context do
  @moduledoc """
  High-level helpers for **propagating observability context** across
  the lifecycle boundaries of the Prismatic Platform — HTTP requests,
  LiveView mount/event flows, async tasks, GenServer messages, PubSub
  broadcasts, and Ecto queries.

  All helpers eventually boil down to `Logger.metadata/1` plumbing,
  but this module gives the boundaries semantically meaningful names
  so that audit and grep are easy:

  ## Examples

      # In a Plug pipeline:
      def call(conn, _opts) do
        Context.attach_request_context(conn, %{request_id: get_request_id(conn)})
      end

      # In a LiveView mount:
      def mount(_params, session, socket) do
        socket = Context.attach_liveview_context(socket, %{
          request_id: session["request_id"],
          user_id: get_in(socket.assigns, [:current_user, :id]),
          view: __MODULE__
        })
        {:ok, socket}
      end

      # In a DD case workflow:
      Context.with_context([case_id: case.id, entity_id: entity.id], fn ->
        run_pipeline()
      end)

      # Crossing an async boundary:
      Context.async_with_context(fn ->
        do_work()
      end)
  """

  @typedoc "Anything that can be normalized into a keyword list."
  @type ctx :: keyword() | map()

  # ---------------------------------------------------------------- core

  @doc """
  Set `Logger.metadata/1` for the duration of `fun` and restore the
  prior metadata afterwards (even on raise).
  """
  @spec with_context(ctx(), (-> result)) :: result when result: var
  def with_context(ctx, fun) when is_function(fun, 0) do
    list = to_keyword(ctx)
    previous = Logger.metadata()
    Logger.metadata(list)

    try do
      fun.()
    after
      Logger.reset_metadata(previous)
    end
  end

  @doc """
  Run `fun` in a fresh `Task.async`-spawned process with the caller's
  current `Logger.metadata/0` reinstated. Use everywhere you'd
  otherwise call `Task.async/1` directly.
  """
  @spec async_with_context((-> term())) :: Task.t()
  def async_with_context(fun) when is_function(fun, 0) do
    parent = Logger.metadata()

    Task.async(fn ->
      Logger.metadata(parent)
      fun.()
    end)
  end

  @doc """
  `Task.Supervisor.async_nolink/3` variant. Safer for fire-and-forget
  work that shouldn't bring down its supervisor on failure.
  """
  @spec async_with_context(Supervisor.supervisor(), (-> term())) :: Task.t()
  def async_with_context(supervisor, fun) when is_function(fun, 0) do
    parent = Logger.metadata()

    Task.Supervisor.async_nolink(supervisor, fn ->
      Logger.metadata(parent)
      fun.()
    end)
  end

  @doc """
  Capture current Logger metadata so it can be passed across a
  non-process boundary (Oban job args, MFA jobs, etc.).
  """
  @spec capture() :: keyword()
  def capture, do: Logger.metadata()

  @doc """
  Reinstall previously captured metadata on the current process.
  """
  @spec restore(keyword()) :: :ok
  def restore(metadata) when is_list(metadata) do
    Logger.metadata(metadata)
    :ok
  end

  # ---------------------------------------------------------------- attach helpers

  @doc """
  Set HTTP-request-scoped metadata on the current process. Returns
  the conn unchanged for pipeline use. Plug-friendly.
  """
  @spec attach_request_context(Plug.Conn.t(), ctx()) :: Plug.Conn.t()
  def attach_request_context(%Plug.Conn{} = conn, extra \\ []) do
    extra_kw = to_keyword(extra)

    request_id = Keyword.get(extra_kw, :request_id) || conn_request_id(conn)
    method = conn.method
    route = conn.request_path

    Logger.metadata(
      Keyword.merge(
        [
          request_id: request_id,
          method: method,
          route: route
        ],
        extra_kw
      )
    )

    conn
  end

  @doc """
  Apply LiveView-scoped metadata. Returns the socket unchanged.

  Call from `on_mount` callbacks. The socket's connection params can
  be extracted via `Phoenix.LiveView.get_connect_info/2` or set
  manually by the caller.
  """
  @spec attach_liveview_context(socket :: term(), ctx()) :: term()
  def attach_liveview_context(socket, ctx \\ []) do
    list =
      ctx
      |> to_keyword()
      |> Keyword.put_new(:transport, :live_view)

    Logger.metadata(list)
    socket
  end

  @doc """
  Apply DD-case-scoped metadata. Use at the entry point of any case
  pipeline so all subsequent logs (Ecto queries, OSINT lookups,
  agent invocations) carry `case_id` / `entity_id`.
  """
  @spec attach_case_context(ctx()) :: :ok
  def attach_case_context(ctx) do
    Logger.metadata(to_keyword(ctx))
    :ok
  end

  # ---------------------------------------------------------------- private

  defp to_keyword(list) when is_list(list), do: list

  defp to_keyword(map) when is_map(map) and not is_struct(map),
    do: Enum.map(map, fn {k, v} -> {ensure_atom(k), v} end)

  defp to_keyword(other), do: [value: other]

  defp ensure_atom(k) when is_atom(k), do: k

  # ZERO: use String.to_existing_atom — never create new atoms from
  # arbitrary string input (atom table is finite). Callers passing
  # string-keyed maps must already have the corresponding atoms loaded
  # (which is the case for canonical metadata keys defined in
  # `Prismatic.Observability.Defaults`).
  defp ensure_atom(k) when is_binary(k) do
    String.to_existing_atom(k)
  rescue
    ArgumentError -> :__unknown_metadata_key__
  end

  defp conn_request_id(%Plug.Conn{} = conn) do
    case Plug.Conn.get_resp_header(conn, "x-request-id") do
      [id | _] -> id
      [] -> nil
    end
  end
end
