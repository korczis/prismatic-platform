defmodule PrismaticWeb.Alerts.AuthAlerts do
  @moduledoc """
  Alert definitions and evaluation engine for authentication security.

  Monitors authentication metrics and triggers alerts for:
  - Cache performance degradation
  - Token cleanup failures
  - Brute force attacks
  - Mass account lockouts
  - System capacity issues

  ## Alert Configuration

  Each alert has:
  - **Condition**: Metric threshold or pattern to detect
  - **Severity**: `:info`, `:warning`, `:critical`
  - **Message**: Human-readable alert description
  - **Action**: Recommended remediation steps

  ## Usage

      # Start the alert monitor
      PrismaticWeb.Alerts.AuthAlerts.start_link([])

      # Check current alerts
      PrismaticWeb.Alerts.AuthAlerts.active_alerts()

      # Subscribe to alert notifications
      PrismaticWeb.Alerts.AuthAlerts.subscribe()
  """

  use GenServer

  alias PrismaticWeb.Telemetry.AuthMetrics

  require Logger

  @check_interval to_timeout(minute: 1)

  defmodule Alert do
    @moduledoc "Alert definition and state"

    @type severity :: :info | :warning | :critical

    @type t :: %__MODULE__{
            id: atom(),
            severity: severity(),
            message: String.t(),
            action: String.t(),
            triggered_at: DateTime.t() | nil,
            value: any(),
            metadata: map()
          }

    defstruct [
      :id,
      :severity,
      :message,
      :action,
      :triggered_at,
      :value,
      metadata: %{}
    ]
  end

  ## Client API

  @doc """
  Starts the auth alerts monitor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns list of currently active alerts.
  """
  @spec active_alerts() :: term()
  def active_alerts do
    GenServer.call(__MODULE__, :active_alerts, 30_000)
  end

  @doc """
  Returns alert history (last 100 alerts).
  """
  @spec alert_history(term()) :: term()
  def alert_history(limit \\ 100) do
    GenServer.call(__MODULE__, {:alert_history, limit}, 30_000)
  end

  @doc """
  Subscribes to alert notifications via PubSub.
  """
  @spec subscribe() :: term()
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "auth:alerts")
  end

  @doc """
  Manually triggers alert evaluation (for testing).
  """
  @spec evaluate_now() :: term()
  def evaluate_now do
    GenServer.cast(__MODULE__, :evaluate)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Schedule periodic alert evaluation
    schedule_evaluation()

    state = %{
      active: %{},
      history: []
    }

    Logger.info("[AuthAlerts] Alert monitor started")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:active_alerts, _from, state) do
    alerts = Map.values(state.active)
    {:reply, alerts, state}
  end

  @impl true
  def handle_call({:alert_history, limit}, _from, state) do
    history = Enum.take(state.history, limit)
    {:reply, history, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(:evaluate, state) do
    new_state = evaluate_all_alerts(state)
    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:evaluate_alerts, state) do
    new_state = evaluate_all_alerts(state)
    schedule_evaluation()
    {:noreply, new_state}
  end

  ## Private Functions

  defp schedule_evaluation do
    Process.send_after(self(), :evaluate_alerts, @check_interval)
  end

  defp evaluate_all_alerts(state) do
    stats = AuthMetrics.get_stats()
    health = AuthMetrics.health_status()

    alert_definitions = [
      # Cache Performance Alerts
      {:cache_hit_rate_low,
       fn ->
         hit_rate = stats.cache.hit_rate / 100

         if hit_rate < 0.9 do
           %Alert{
             id: :cache_hit_rate_low,
             severity: :warning,
             message: "User cache hit rate below 90%: #{Float.round(hit_rate * 100, 1)}%",
             action: "Investigate cache invalidation patterns and consider increasing TTL",
             value: hit_rate,
             metadata: %{cache_stats: stats.cache}
           }
         end
       end},
      {:cache_memory_high,
       fn ->
         memory_mb = stats.cache.memory_mb

         if memory_mb > 100 do
           %Alert{
             id: :cache_memory_high,
             severity: :warning,
             message: "User cache memory exceeds 100MB: #{memory_mb}MB",
             action: "Consider reducing TTL or increasing cleanup frequency",
             value: memory_mb,
             metadata: %{cache_stats: stats.cache}
           }
         end
       end},

      # Token Cleanup Alerts
      {:token_cleanup_failed,
       fn ->
         delay_hours = health.cleanup_delay_seconds / 3600

         if delay_hours > 25 do
           %Alert{
             id: :token_cleanup_failed,
             severity: :critical,
             message: "Token cleanup hasn't run in #{Float.round(delay_hours, 1)} hours",
             action: "Check TokenCleanup GenServer status and review logs",
             value: delay_hours,
             metadata: %{cleanup_stats: stats.token_cleanup}
           }
         end
       end},
      {:token_accumulation,
       fn ->
         # This would need database query - simplified for now
         # In production, query: SELECT COUNT(*) FROM user_tokens WHERE inserted_at < NOW() - INTERVAL '30 days'
         if stats.token_cleanup.total_runs == 0 do
           %Alert{
             id: :token_accumulation,
             severity: :info,
             message: "No token cleanup runs detected yet",
             action: "Wait for first cleanup cycle or manually trigger",
             value: 0
           }
         end
       end},

      # Attack Detection Alerts
      {:brute_force_attack,
       fn ->
         blocks_last_5min = stats.rate_limiting.total_blocks

         # In production, this should track time windows
         # Simplified: trigger if > 100 total blocks
         if blocks_last_5min > 100 do
           %Alert{
             id: :brute_force_attack,
             severity: :critical,
             message: "Possible brute-force attack: #{blocks_last_5min} rate limit blocks detected",
             action: "Review blocked IPs and consider adding to firewall",
             value: blocks_last_5min,
             metadata: %{
               top_ips: stats.rate_limiting.top_blocked_ips,
               active_lockouts: stats.rate_limiting.active_lockouts
             }
           }
         end
       end},
      {:mass_account_lockout,
       fn ->
         locked_count = stats.account_security.currently_locked

         if locked_count > 50 do
           %Alert{
             id: :mass_account_lockout,
             severity: :critical,
             message: "Mass account lockouts: #{locked_count} accounts currently locked",
             action: "Investigate for credential stuffing attack",
             value: locked_count,
             metadata: %{account_stats: stats.account_security}
           }
         end
       end},

      # Capacity Alerts
      {:high_failed_login_rate,
       fn ->
         # This would need time-series data - simplified
         # In production: track failed logins per minute
         if stats.rate_limiting.total_blocks > 1000 do
           %Alert{
             id: :high_failed_login_rate,
             severity: :warning,
             message: "High failed login rate detected",
             action: "Monitor for distributed attack patterns",
             value: stats.rate_limiting.total_blocks
           }
         end
       end},

      # Health Check Alerts
      {:system_degraded,
       fn ->
         if health.status in [:degraded, :critical] do
           %Alert{
             id: :system_degraded,
             severity: :warning,
             message: "Authentication system health: #{health.status}",
             action: "Review health checks: #{inspect(health.checks)}",
             value: health.status,
             metadata: %{health: health}
           }
         end
       end}
    ]

    # Evaluate all alerts
    triggered_alerts =
      Enum.reduce(alert_definitions, %{}, fn {id, evaluator}, acc ->
        case evaluator.() do
          %Alert{} = alert ->
            alert = %{alert | triggered_at: DateTime.truncate(DateTime.utc_now(), :second)}
            Map.put(acc, id, alert)

          nil ->
            acc
        end
      end)

    # Detect new alerts (not in previous active set)
    new_alerts =
      Enum.filter(triggered_alerts, fn {id, _alert} ->
        not Map.has_key?(state.active, id)
      end)

    # Detect resolved alerts (in previous active, not in triggered)
    resolved_alerts =
      Enum.filter(state.active, fn {id, _alert} ->
        not Map.has_key?(triggered_alerts, id)
      end)

    # Publish new alerts
    Enum.each(new_alerts, fn {_id, alert} ->
      publish_alert(:triggered, alert)
      log_alert(:triggered, alert)
    end)

    # Publish resolved alerts
    Enum.each(resolved_alerts, fn {_id, alert} ->
      publish_alert(:resolved, alert)
      log_alert(:resolved, alert)
    end)

    # Update history
    new_history_entries =
      Enum.map(new_alerts, fn {_id, alert} ->
        {DateTime.truncate(DateTime.utc_now(), :second), :triggered, alert}
      end)

    resolved_history_entries =
      Enum.map(resolved_alerts, fn {_id, alert} ->
        {DateTime.truncate(DateTime.utc_now(), :second), :resolved, alert}
      end)

    updated_history = Enum.take(new_history_entries ++ resolved_history_entries ++ state.history, 100)

    %{state | active: triggered_alerts, history: updated_history}
  end

  defp publish_alert(status, alert) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "auth:alerts",
      {:alert, status, alert}
    )
  end

  defp log_alert(:triggered, alert) do
    log_level =
      case alert.severity do
        :critical -> :error
        :warning -> :warning
        :info -> :info
      end

    Logger.log(log_level, """
    [AuthAlert] TRIGGERED: #{alert.id}
    Severity: #{alert.severity}
    Message: #{alert.message}
    Action: #{alert.action}
    Value: #{inspect(alert.value)}
    """)
  end

  defp log_alert(:resolved, alert) do
    Logger.info("""
    [AuthAlert] RESOLVED: #{alert.id}
    Was: #{alert.severity}
    Message: #{alert.message}
    """)
  end

  @doc """
  Returns alert definitions for documentation/testing.
  """
  @spec alert_definitions() :: term()
  def alert_definitions do
    [
      %{
        id: :cache_hit_rate_low,
        condition: "cache_hit_rate < 0.9",
        severity: :warning,
        message: "User cache hit rate below 90%",
        action: "Investigate cache invalidation patterns"
      },
      %{
        id: :cache_memory_high,
        condition: "cache_memory_bytes > 100_000_000",
        severity: :warning,
        message: "User cache memory exceeds 100MB",
        action: "Consider reducing TTL or increasing cleanup frequency"
      },
      %{
        id: :token_cleanup_failed,
        condition: "token_cleanup.last_run > 25 hours ago",
        severity: :critical,
        message: "Token cleanup hasn't run in over 25 hours",
        action: "Check TokenCleanup GenServer status"
      },
      %{
        id: :token_accumulation,
        condition: "expired_tokens_count > 50_000",
        severity: :warning,
        message: "Excessive expired tokens in database",
        action: "Manually trigger cleanup or increase frequency"
      },
      %{
        id: :brute_force_attack,
        condition: "rate_limit.blocked.count > 100 in 5 minutes",
        severity: :critical,
        message: "Possible brute-force attack detected",
        action: "Review blocked IPs, consider firewall rules"
      },
      %{
        id: :mass_account_lockout,
        condition: "account_lockout.triggered > 50 in 1 hour",
        severity: :critical,
        message: "Mass account lockouts detected",
        action: "Investigate for credential stuffing attack"
      },
      %{
        id: :high_failed_login_rate,
        condition: "failed_logins > 1000 per minute",
        severity: :warning,
        message: "High failed login rate",
        action: "Monitor for distributed attack"
      },
      %{
        id: :system_degraded,
        condition: "health.status in [:degraded, :critical]",
        severity: :warning,
        message: "Authentication system health degraded",
        action: "Review health checks and system metrics"
      }
    ]
  end
end
