defmodule Prismatic.PromptLibrary.Cache.SingleFlight do
  @moduledoc """
  Single-flight (a.k.a. request-coalescing / stampede protection) for expensive
  identical concurrent computations — e.g. a provider call for the same render
  key. This is a genuinely new capability: the Phase 0 audit confirmed **no
  single-flight/stampede protection exists anywhere in the codebase**.

  ## Guarantee

  When N callers invoke `run/3` with the SAME `key` concurrently, exactly ONE
  of them executes `fun`; the other N-1 block until that execution finishes and
  then receive the *same* result (whether `{:ok, _}` or `{:error, _}`). Once no
  execution is in-flight for a key, the next `run/3` executes fresh — this only
  coalesces *overlapping* calls, it is not a cache.

  ## Design (plain OTP, no new dependency)

  A single coordinator GenServer tracks, per key, the leader pid and the list of
  waiter pids. Registration (`begin`) and completion (`complete`) are serialised
  through the GenServer so the leader-election is race-free:

    * First caller for a key becomes the **leader**, runs `fun` in its own
      process, then hands the result back for fan-out to any waiters.
    * Concurrent callers become **waiters**: they block in `receive` for the
      leader's result (bounded by `opts[:timeout_ms]`, default `30_000`).

  ## Crash safety

  The coordinator monitors the leader. If the leader process dies before
  completing (killed externally, or the node-local process crashes), waiters are
  sent an `{:error, {:single_flight_leader_down, reason}}` result instead of
  hanging until timeout. If `fun` itself raises/throws, the leader catches it,
  fans out `{:error, {:single_flight_exception, ...}}` to waiters, and returns
  that error to its own caller too.

  ## Graceful degradation

  If the coordinator is not running, `run/3` falls back to executing `fun`
  directly (no coalescing) rather than crashing the caller — cache
  infrastructure being unavailable must never turn into a hard failure.

  ## Telemetry

  Waiters (never the leader) emit
  `[:prismatic, :prompt_library, :cache, :single_flight_wait]` with a
  `%{duration: native_time}` measurement.
  """

  use GenServer
  require Logger

  @default_timeout_ms 30_000
  @result_tag :prompt_library_single_flight_result

  @typedoc "Result of the coalesced computation."
  @type result :: {:ok, term()} | {:error, term()}

  # --- lifecycle ---

  @doc "Starts the single-flight coordinator."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @impl GenServer
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    # inflight: key => %{leader: pid, monitor_ref: ref, waiters: [pid]}
    {:ok, %{inflight: %{}, leader_keys: %{}}}
  end

  # --- public API ---

  @doc """
  Runs `fun` for `key`, coalescing concurrent identical calls.

  Returns `fun`'s `{:ok, term()} | {:error, term()}` result. Waiters get the
  leader's result; a leader/`fun` failure surfaces as `{:error, reason}` to all
  participants rather than hanging.

  Options: `:timeout_ms` (waiter wait bound, default `#{@default_timeout_ms}`),
  `:name` (coordinator name, default `#{inspect(__MODULE__)}`).
  """
  @spec run(String.t(), (-> result()), keyword()) :: result()
  def run(key, fun, opts \\ []) when is_binary(key) and is_function(fun, 0) do
    server = Keyword.get(opts, :name, __MODULE__)
    timeout_ms = Keyword.get(opts, :timeout_ms, @default_timeout_ms)

    case begin(server, key) do
      :leader -> run_as_leader(server, key, fun)
      :wait -> wait_for_result(key, timeout_ms)
      :no_coordinator -> execute(fun)
    end
  end

  # --- leader / waiter paths ---

  @spec run_as_leader(GenServer.server(), String.t(), (-> result())) :: result()
  defp run_as_leader(server, key, fun) do
    result = execute(fun)

    # execute/1 already traps raises/throws; guard only the complete/2 call so a
    # coordinator that vanished mid-flight cannot crash the leader. The computed
    # result is returned regardless (fun is never re-executed).
    try do
      GenServer.call(server, {:complete, key, result})
    catch
      :exit, _reason -> :ok
    end

    result
  end

  @spec wait_for_result(String.t(), timeout()) :: result()
  defp wait_for_result(key, timeout_ms) do
    started = System.monotonic_time()

    receive do
      {@result_tag, ^key, result} ->
        emit_wait(System.monotonic_time() - started)
        result
    after
      timeout_ms ->
        emit_wait(System.monotonic_time() - started)
        {:error, :single_flight_timeout}
    end
  end

  # Execute the coalesced function, trapping raises/throws into an error tuple so
  # a misbehaving `fun` never crashes the leader (and thus strands waiters).
  @spec execute((-> result())) :: result()
  defp execute(fun) do
    case fun.() do
      {:ok, _} = ok -> ok
      {:error, _} = err -> err
      other -> {:ok, other}
    end

    # ZERO:BARE_RESCUE_OK - top-level error boundary: `fun` is caller-supplied
    # and must never be allowed to crash the SingleFlight leader, which would
    # strand every waiter blocked on this key.
  rescue
    exception ->
      {:error, {:single_flight_exception, Exception.message(exception)}}
  catch
    kind, reason ->
      {:error, {:single_flight_caught, kind, reason}}
  end

  @spec begin(GenServer.server(), String.t()) :: :leader | :wait | :no_coordinator
  defp begin(server, key) do
    GenServer.call(server, {:begin, key}, :infinity)
  catch
    :exit, _reason -> :no_coordinator
  end

  @spec emit_wait(integer()) :: :ok
  defp emit_wait(duration) do
    :telemetry.execute(
      [:prismatic, :prompt_library, :cache, :single_flight_wait],
      %{duration: duration},
      %{layer: :single_flight}
    )

    :ok
  end

  # --- GenServer callbacks ---

  @impl GenServer
  def handle_call({:begin, key}, {caller, _tag}, state) do
    case Map.get(state.inflight, key) do
      nil ->
        ref = Process.monitor(caller)

        entry = %{leader: caller, monitor_ref: ref, waiters: []}

        state = %{
          state
          | inflight: Map.put(state.inflight, key, entry),
            leader_keys: Map.put(state.leader_keys, ref, key)
        }

        {:reply, :leader, state}

      %{waiters: waiters} = entry ->
        entry = %{entry | waiters: [caller | waiters]}
        {:reply, :wait, %{state | inflight: Map.put(state.inflight, key, entry)}}
    end
  end

  @impl GenServer
  def handle_call({:complete, key, result}, _from, state) do
    state =
      case Map.pop(state.inflight, key) do
        {nil, inflight} ->
          %{state | inflight: inflight}

        {%{monitor_ref: ref, waiters: waiters}, inflight} ->
          Process.demonitor(ref, [:flush])
          fan_out(key, waiters, result)

          %{
            state
            | inflight: inflight,
              leader_keys: Map.delete(state.leader_keys, ref)
          }
      end

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    case Map.pop(state.leader_keys, ref) do
      {nil, _leader_keys} ->
        {:noreply, state}

      {key, leader_keys} ->
        state = %{state | leader_keys: leader_keys}

        case Map.pop(state.inflight, key) do
          {nil, inflight} ->
            {:noreply, %{state | inflight: inflight}}

          {%{waiters: waiters}, inflight} ->
            fan_out(key, waiters, {:error, {:single_flight_leader_down, reason}})
            {:noreply, %{state | inflight: inflight}}
        end
    end
  end

  def handle_info(_msg, state), do: {:noreply, state}

  @spec fan_out(String.t(), [pid()], result()) :: :ok
  defp fan_out(key, waiters, result) do
    Enum.each(waiters, fn waiter -> send(waiter, {@result_tag, key, result}) end)
    :ok
  end
end
