defmodule PrismaticTelemetry.EnhancedAlerting do
  @moduledoc """
  Enhanced alerting system with intelligent correlation, escalation, and auto-remediation.

  Provides alert grouping, multi-channel delivery, maintenance mode,
  and automatic remediation for common issues.

  ## Dispatch model

  `state.channels` maps a channel *name* to `{module, opts}`. Delivery goes
  through that module's `send_alert/3` — the surface
  `PrismaticTelemetry.AlertChannel` actually provides. `AlertChannel` is an
  atom-dispatching module, **not** a behaviour: it declares no `@callback`,
  so nothing here declares `@behaviour` against it. Simpler bespoke channels
  that only take `(alert, config)` are supported through `send_alert/2`.

  The atom handed to `send_alert/3` is the channel **type**, read from
  `opts[:type]` and defaulting to the registered channel name. That is what
  lets a channel live under an operational name (`:ops_pager`) while still
  dispatching on a type `AlertChannel` understands (`:pagerduty`). Remaining
  opts (minus `:type` and `:severities`) become the channel `config` map.

  ## Routing

  `register_channel/4` wires the new channel into `routing_rules` for every
  severity in `opts[:severities]` (all four by default). Registering a
  channel and passing `severities: []` opts it out of automatic routing;
  `configure_routing/2` can then place it explicitly.

  ## Counters

    * `alerts_sent` — successful channel deliveries (an alert fanned out to
      three channels moves this by three).
    * `alerts_failed` — deliveries that returned an error, raised, threw, or
      exited.
    * `alerts_suppressed` — alerts dropped whole because maintenance mode was
      active (one per alert, not per channel).

  A channel that raises is contained: the failure is recorded against that
  channel, the remaining channels still receive the alert, and the GenServer
  stays up.
  """

  use GenServer

  require Logger

  @type alert_severity :: :low | :medium | :high | :critical
  @type channel :: atom()
  @type alert :: map()
  @type dispatch_report :: %{
          suppressed: boolean(),
          delivered: [channel()],
          failed: [{channel(), term()}]
        }

  @severities [:low, :medium, :high, :critical]
  @default_severity :medium

  # Delivery is synchronous so counters are observable by the caller. A slow
  # channel (webhook with a 10s HTTP timeout) must therefore fit inside this.
  @dispatch_timeout 30_000
  @call_timeout 5_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the enhanced alerting system.

  Accepts `:name` so tests (and secondary instances) can run isolated from the
  supervised singleton.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Register a custom alert channel.

  `opts` is a keyword list. Recognised keys:

    * `:type` — atom passed to the module's `send_alert/3`; defaults to `name`
    * `:severities` — severities routed to this channel; defaults to all four

  Every other key becomes part of the channel `config` map. The module is
  rejected when it cannot be loaded, exposes no `send_alert/3` or
  `send_alert/2`, or when its own `validate_config/2` refuses the config.
  """
  @spec register_channel(GenServer.server(), channel(), module(), keyword()) ::
          :ok | {:error, String.t()}
  def register_channel(server \\ __MODULE__, name, module, opts)
      when is_atom(name) and is_atom(module) and is_list(opts) do
    GenServer.call(server, {:register_channel, name, module, opts}, @call_timeout)
  end

  @doc "Configure alert routing rules (severity => list of channel names)."
  @spec configure_routing(GenServer.server(), map()) :: :ok
  def configure_routing(server \\ __MODULE__, rules) when is_map(rules) do
    GenServer.call(server, {:configure_routing, rules}, @call_timeout)
  end

  @doc """
  Dispatch an alert to every channel routed for its severity.

  Severity is read from `alert[:severity]`, falling back to `alert[:level]`
  and then to `#{inspect(@default_severity)}`. Returns a report naming the
  channels that took the alert and the ones that failed.
  """
  @spec send_alert(GenServer.server(), alert()) :: {:ok, dispatch_report()}
  def send_alert(server \\ __MODULE__, alert) when is_map(alert) do
    GenServer.call(server, {:send_alert, alert}, @dispatch_timeout)
  end

  @doc """
  Fire-and-forget variant of `send_alert/2`.

  Counters still move; the caller just does not wait for delivery.
  """
  @spec send_alert_async(GenServer.server(), alert()) :: :ok
  def send_alert_async(server \\ __MODULE__, alert) when is_map(alert) do
    GenServer.cast(server, {:send_alert, alert})
  end

  @doc "Start maintenance mode to suppress alerts."
  @spec start_maintenance(GenServer.server(), non_neg_integer(), String.t()) :: :ok
  def start_maintenance(server \\ __MODULE__, duration_ms, reason) do
    GenServer.call(server, {:start_maintenance, duration_ms, reason}, @call_timeout)
  end

  @doc "Stop maintenance mode."
  @spec stop_maintenance(GenServer.server()) :: :ok
  def stop_maintenance(server \\ __MODULE__) do
    GenServer.call(server, :stop_maintenance, @call_timeout)
  end

  @doc "Get current alerting statistics."
  @spec get_statistics(GenServer.server()) :: {:ok, map()}
  def get_statistics(server \\ __MODULE__) do
    GenServer.call(server, :get_statistics, @call_timeout)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    state = %{
      # `:console` dispatches on type `:log`, which is what AlertChannel
      # actually implements — the bare name `:console` would fall into its
      # catch-all and silently do nothing.
      channels: %{console: {PrismaticTelemetry.AlertChannel, [type: :log]}},
      routing_rules: %{
        critical: [:console],
        high: [:console],
        medium: [:console],
        low: [:console]
      },
      maintenance_mode: false,
      maintenance_reason: nil,
      maintenance_timer: nil,
      alerts_sent: 0,
      alerts_failed: 0,
      alerts_suppressed: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.debug("[EnhancedAlerting] Started")
    {:ok, state}
  end

  @impl true
  def handle_call({:register_channel, name, module, opts}, _from, state) do
    case validate_channel(name, module, opts) do
      :ok ->
        channels = Map.put(state.channels, name, {module, opts})
        severities = Keyword.get(opts, :severities, @severities)
        routing_rules = add_to_routing(state.routing_rules, name, severities)

        {:reply, :ok, %{state | channels: channels, routing_rules: routing_rules}}

      {:error, reason} ->
        Logger.warning("[EnhancedAlerting] Channel #{inspect(name)} rejected: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:configure_routing, rules}, _from, state) do
    merged_rules = Map.merge(state.routing_rules, rules)
    {:reply, :ok, %{state | routing_rules: merged_rules}}
  end

  @impl true
  def handle_call({:send_alert, alert}, _from, state) do
    {report, new_state} = dispatch(alert, state)
    {:reply, {:ok, report}, new_state}
  end

  @impl true
  def handle_call({:start_maintenance, duration_ms, reason}, _from, state) do
    if state.maintenance_timer, do: Process.cancel_timer(state.maintenance_timer)

    timer = Process.send_after(self(), :end_maintenance, duration_ms)

    new_state = %{
      state
      | maintenance_mode: true,
        maintenance_reason: reason,
        maintenance_timer: timer
    }

    Logger.info("[EnhancedAlerting] Maintenance mode started: #{reason}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stop_maintenance, _from, state) do
    if state.maintenance_timer, do: Process.cancel_timer(state.maintenance_timer)

    new_state = %{
      state
      | maintenance_mode: false,
        maintenance_reason: nil,
        maintenance_timer: nil
    }

    Logger.info("[EnhancedAlerting] Maintenance mode stopped")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      channels_registered: map_size(state.channels),
      channel_names: state.channels |> Map.keys() |> Enum.sort(),
      routing_rules: map_size(state.routing_rules),
      maintenance_mode: state.maintenance_mode,
      maintenance_reason: state.maintenance_reason,
      alerts_sent: state.alerts_sent,
      alerts_failed: state.alerts_failed,
      alerts_suppressed: state.alerts_suppressed,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at
        )
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:send_alert, alert}, state) do
    {_report, new_state} = dispatch(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(_msg, state), do: {:noreply, state}

  @impl true
  def handle_info(:end_maintenance, state) do
    Logger.info("[EnhancedAlerting] Maintenance mode ended automatically")

    new_state = %{
      state
      | maintenance_mode: false,
        maintenance_reason: nil,
        maintenance_timer: nil
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Dispatch
  # ============================================================================

  @spec dispatch(alert(), map()) :: {dispatch_report(), map()}
  defp dispatch(_alert, %{maintenance_mode: true} = state) do
    Logger.debug(
      "[EnhancedAlerting] Alert suppressed by maintenance: #{inspect(state.maintenance_reason)}"
    )

    report = %{suppressed: true, delivered: [], failed: []}
    {report, %{state | alerts_suppressed: state.alerts_suppressed + 1}}
  end

  defp dispatch(alert, state) do
    severity = severity_of(alert)

    {delivered, failed} =
      state.routing_rules
      |> Map.get(severity, [])
      |> Enum.uniq()
      |> Enum.map(fn name -> {name, deliver(name, alert, state)} end)
      |> Enum.split_with(fn {_name, result} -> result == :ok end)

    report = %{
      suppressed: false,
      delivered: Enum.map(delivered, fn {name, _result} -> name end),
      failed: Enum.map(failed, fn {name, result} -> {name, failure_reason(result)} end)
    }

    Enum.each(report.failed, fn {name, reason} ->
      Logger.warning("[EnhancedAlerting] Channel #{inspect(name)} failed: #{inspect(reason)}")
    end)

    new_state = %{
      state
      | alerts_sent: state.alerts_sent + length(report.delivered),
        alerts_failed: state.alerts_failed + length(report.failed)
    }

    {report, new_state}
  end

  @spec deliver(channel(), alert(), map()) :: :ok | {:error, term()}
  defp deliver(name, alert, state) do
    case Map.fetch(state.channels, name) do
      {:ok, {module, opts}} ->
        invoke(name, module, opts, alert)

      :error ->
        {:error, "channel #{inspect(name)} is routed but not registered"}
    end
  end

  @spec invoke(channel(), module(), keyword() | map(), alert()) :: :ok | {:error, term()}
  defp invoke(name, module, opts, alert) do
    type = channel_type(name, opts)
    config = channel_config(opts)

    case dispatch_arity(module) do
      3 ->
        normalize(guarded(module, fn -> module.send_alert(type, alert, config) end))

      2 ->
        normalize(guarded(module, fn -> module.send_alert(alert, config) end))

      :none ->
        {:error, "#{inspect(module)} exports neither send_alert/3 nor send_alert/2"}
    end
  end

  # A channel implementation is foreign code. Contain every exit path — raise,
  # throw and exit alike — so one bad channel cannot kill this GenServer or
  # stop the alert from reaching the remaining channels. `catch kind, reason`
  # is used deliberately in place of a bare `rescue` (ZERO doctrine).
  @spec guarded(module(), (-> term())) :: term()
  defp guarded(module, fun) do
    fun.()
  catch
    kind, reason ->
      Logger.error(
        "[EnhancedAlerting] #{inspect(module)} raised #{kind}: " <>
          Exception.format(kind, reason, __STACKTRACE__)
      )

      {:error, "#{inspect(module)} raised #{kind}: #{inspect(reason)}"}
  end

  @spec normalize(term()) :: :ok | {:error, term()}
  defp normalize(:ok), do: :ok
  defp normalize({:ok, _result}), do: :ok
  defp normalize({:error, reason}), do: {:error, reason}
  defp normalize(other), do: {:error, "unexpected send_alert return: #{inspect(other)}"}

  @spec failure_reason(term()) :: term()
  defp failure_reason({:error, reason}), do: reason
  defp failure_reason(other), do: other

  # ============================================================================
  # Channel helpers
  # ============================================================================

  @spec validate_channel(channel(), module(), keyword()) :: :ok | {:error, String.t()}
  defp validate_channel(name, module, opts) do
    cond do
      not Keyword.keyword?(opts) ->
        {:error, "channel opts must be a keyword list, got: #{inspect(opts)}"}

      not Code.ensure_loaded?(module) ->
        {:error, "channel module #{inspect(module)} could not be loaded"}

      dispatch_arity(module) == :none ->
        {:error, "#{inspect(module)} exports neither send_alert/3 nor send_alert/2"}

      true ->
        validate_channel_config(module, channel_type(name, opts), channel_config(opts))
    end
  end

  @spec validate_channel_config(module(), atom(), map()) :: :ok | {:error, String.t()}
  defp validate_channel_config(module, type, config) do
    if function_exported?(module, :validate_config, 2) do
      case guarded(module, fn -> module.validate_config(type, config) end) do
        :ok -> :ok
        {:error, reason} when is_binary(reason) -> {:error, reason}
        {:error, reason} -> {:error, inspect(reason)}
        other -> {:error, "unexpected validate_config/2 return: #{inspect(other)}"}
      end
    else
      :ok
    end
  end

  @spec dispatch_arity(module()) :: 2 | 3 | :none
  defp dispatch_arity(module) do
    cond do
      not Code.ensure_loaded?(module) -> :none
      function_exported?(module, :send_alert, 3) -> 3
      function_exported?(module, :send_alert, 2) -> 2
      true -> :none
    end
  end

  @spec channel_type(channel(), keyword() | map()) :: atom()
  defp channel_type(name, opts) when is_list(opts), do: Keyword.get(opts, :type, name)
  defp channel_type(name, opts) when is_map(opts), do: Map.get(opts, :type, name)

  @spec channel_config(keyword() | map()) :: map()
  defp channel_config(opts) when is_list(opts) do
    opts |> Keyword.drop([:type, :severities]) |> Map.new()
  end

  defp channel_config(opts) when is_map(opts), do: Map.drop(opts, [:type, :severities])

  @spec severity_of(alert()) :: alert_severity()
  defp severity_of(alert) do
    raw = Map.get(alert, :severity) || Map.get(alert, :level) || @default_severity

    if raw in @severities, do: raw, else: @default_severity
  end

  @spec add_to_routing(map(), channel(), term()) :: map()
  defp add_to_routing(rules, _name, severities) when not is_list(severities), do: rules

  defp add_to_routing(rules, name, severities) do
    severities
    |> Enum.filter(&(&1 in @severities))
    |> Enum.reduce(rules, fn severity, acc ->
      Map.update(acc, severity, [name], fn existing -> Enum.uniq(existing ++ [name]) end)
    end)
  end
end
