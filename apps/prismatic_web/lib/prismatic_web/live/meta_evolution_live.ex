defmodule PrismaticWeb.MetaEvolutionLive do
  @moduledoc """
  Meta-Evolution Dashboard - Real-time monitoring and control interface.

  Provides comprehensive real-time monitoring and control interface for the
  ARCHER SUPREME COSMIC CLEARANCE - GENERATION 20 META-EVOLUTION system.

  ## Features

  - **Real-time Evolution Monitoring**: Live status updates and progress tracking
  - **Trinity Gate Dashboard**: Comprehensive Trinity Gate validation status
  - **Safety Monitoring**: Real-time safety status and violation tracking
  - **Predictive Quality Dashboard**: AI prediction models and trend analysis
  - **Emergency Controls**: Emergency stop and containment controls
  - **Evolution History**: Complete evolution audit trail
  - **Performance Metrics**: Evolution performance and success rates

  ## Dashboard Sections

  1. **Evolution Status**: Current evolution state and progress
  2. **Trinity Gates**: Structural, Logical, Formal, Evolution gate status
  3. **Safety Monitor**: Safety level, violations, containment status
  4. **Predictive Quality**: AI predictions and quality trends
  5. **Emergency Controls**: Emergency stop and safety controls
  6. **Metrics & History**: Performance metrics and evolution history

  ## Real-time Updates

  The dashboard subscribes to multiple PubSub channels for real-time updates:
  - `meta_evolution:status` - Evolution status changes
  - `trinity_gate:validation` - Trinity Gate validation results
  - `safety:updates` - Safety status and violation updates
  - `predictive_quality:predictions` - Quality prediction updates
  """

  use PrismaticWeb, :live_view

  require Logger

  alias Prismatic.MetaEvolution.EvolutionEngine
  alias Prismatic.MetaEvolution.TrinityGateEvolution
  alias Prismatic.MetaEvolution.PredictiveQuality
  alias Prismatic.MetaEvolution.SafetyArchitecture

  # SECURITY: Memory safety whitelist for evolution targets
  @known_evolution_targets %{
    "autonomous" => :autonomous,
    "quality" => :quality,
    "performance" => :performance,
    "security" => :security,
    "architecture" => :architecture
  }

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "meta_evolution:status")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "trinity_gate:validation")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "safety:updates")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "predictive_quality:predictions")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "meta_evolution:emergency")

      # Schedule periodic updates
      :timer.send_interval(5000, self(), :update_status)
    end

    socket =
      socket
      |> assign(:page_title, "Meta-Evolution Dashboard")
      |> assign(:current_section, "evolution")
      |> load_evolution_status()
      |> load_trinity_status()
      |> load_safety_status()
      |> load_prediction_status()
      |> load_metrics()
      |> assign(:emergency_stop_confirm, false)
      |> assign(:continuous_evolution_form, %{enabled: false, interval: 21600})

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"section" => section}, _url, socket) do
    {:noreply, assign(socket, :current_section, section)}
  end

  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("analyze_platform", _params, socket) do
    socket =
      case EvolutionEngine.analyze_platform() do
        {:ok, analysis} ->
          socket
          |> assign(:platform_analysis, analysis)
          |> put_flash(:info, "Platform analysis completed successfully")

        {:error, reason} ->
          put_flash(socket, :error, "Platform analysis failed: #{inspect(reason)}")
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("trigger_evolution", %{"target" => target}, socket) do
    target_atom = Map.get(@known_evolution_targets, target)

    socket =
      if target_atom == nil do
        Logger.warning("Unknown evolution target attempted: #{inspect(target)}")
        put_flash(socket, :error, "Unknown evolution target: #{target}")
      else
        case target_atom do
          :autonomous ->
            case EvolutionEngine.evolve_autonomous(safety_level: :high) do
              {:ok, _result} ->
                put_flash(socket, :info, "Autonomous evolution started successfully")

              {:error, :evolution_in_progress} ->
                put_flash(socket, :warning, "Evolution already in progress")

              {:error, reason} ->
                put_flash(socket, :error, "Evolution failed to start: #{inspect(reason)}")
            end

          _ ->
            case EvolutionEngine.evolve_targeted(target_atom, safety_level: :high) do
              {:ok, _result} ->
                put_flash(socket, :info, "Targeted #{target} evolution started successfully")

              {:error, :evolution_in_progress} ->
                put_flash(socket, :warning, "Evolution already in progress")

              {:error, reason} ->
                put_flash(socket, :error, "Evolution failed to start: #{inspect(reason)}")
            end
        end
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("emergency_stop_confirm", _params, socket) do
    socket = assign(socket, :emergency_stop_confirm, true)
    {:noreply, socket}
  end

  @impl true
  def handle_event("emergency_stop_cancel", _params, socket) do
    socket = assign(socket, :emergency_stop_confirm, false)
    {:noreply, socket}
  end

  @impl true
  def handle_event("emergency_stop_execute", _params, socket) do
    :ok = EvolutionEngine.emergency_stop()

    socket =
      socket
      |> assign(:emergency_stop_confirm, false)
      |> put_flash(:error, "EMERGENCY STOP ACTIVATED - All evolution activities halted")
      |> load_evolution_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_continuous_evolution", %{"enabled" => enabled, "interval" => interval}, socket) do
    enabled_bool = enabled == "true"
    interval_int = String.to_integer(interval)

    socket =
      if enabled_bool do
        :ok = EvolutionEngine.enable_continuous_evolution(interval: interval_int * 1000)
        put_flash(socket, :info, "Continuous evolution enabled")
      else
        :ok = EvolutionEngine.disable_continuous_evolution()
        put_flash(socket, :info, "Continuous evolution disabled")
      end

    socket =
      socket
      |> assign(:continuous_evolution_form, %{enabled: enabled_bool, interval: interval_int})
      |> load_evolution_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("enable_safety_monitoring", _params, socket) do
    :ok = SafetyArchitecture.start_safety_monitoring()

    socket =
      socket
      |> put_flash(:info, "Safety monitoring enabled")
      |> load_safety_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("disable_safety_monitoring", _params, socket) do
    :ok = SafetyArchitecture.stop_safety_monitoring()

    socket =
      socket
      |> put_flash(:info, "Safety monitoring disabled")
      |> load_safety_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("enable_trinity_validation", _params, socket) do
    :ok = TrinityGateEvolution.enable_continuous_validation()

    socket =
      socket
      |> put_flash(:info, "Trinity Gate continuous validation enabled")
      |> load_trinity_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("disable_trinity_validation", _params, socket) do
    :ok = TrinityGateEvolution.disable_continuous_validation()

    socket =
      socket
      |> put_flash(:info, "Trinity Gate continuous validation disabled")
      |> load_trinity_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("enable_quality_monitoring", _params, socket) do
    :ok = PredictiveQuality.enable_continuous_monitoring()

    socket =
      socket
      |> put_flash(:info, "Predictive quality monitoring enabled")
      |> load_prediction_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("disable_quality_monitoring", _params, socket) do
    :ok = PredictiveQuality.disable_continuous_monitoring()

    socket =
      socket
      |> put_flash(:info, "Predictive quality monitoring disabled")
      |> load_prediction_status()

    {:noreply, socket}
  end

  @impl true
  def handle_event("train_prediction_models", _params, socket) do
    Task.start(fn ->
      case PredictiveQuality.train_models() do
        {:ok, results} ->
          Phoenix.PubSub.broadcast(
            PrismaticWeb.PubSub,
            "predictive_quality:predictions",
            {:model_training_completed, results, DateTime.utc_now()}
          )

        {:error, reason} ->
          Phoenix.PubSub.broadcast(
            PrismaticWeb.PubSub,
            "predictive_quality:predictions",
            {:model_training_failed, reason, DateTime.utc_now()}
          )
      end
    end)

    socket = put_flash(socket, :info, "Model training started in background")
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_status, socket) do
    socket =
      socket
      |> load_evolution_status()
      |> load_trinity_status()
      |> load_safety_status()
      |> load_prediction_status()
      |> load_metrics()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:evolution_status_changed, new_status, _timestamp}, socket) do
    socket =
      socket
      |> assign(:evolution_status, new_status)
      |> put_flash(:info, "Evolution status updated: #{new_status.status}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:trinity_validation_result, result, _timestamp}, socket) do
    socket =
      socket
      |> load_trinity_status()
      |> put_flash(:info, "Trinity Gate validation completed: #{result.overall_status}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:safety_level_changed, new_level, violations, _timestamp}, socket) do
    flash_type = case new_level do
      :emergency -> :error
      :critical -> :error
      :caution -> :warning
      _ -> :info
    end

    message = "Safety level changed to: #{String.upcase(to_string(new_level))}"
    message = if length(violations) > 0 do
      "#{message} (#{length(violations)} violations detected)"
    else
      message
    end

    socket =
      socket
      |> load_safety_status()
      |> put_flash(flash_type, message)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:emergency_rollback_activated, _timestamp}, socket) do
    socket =
      socket
      |> load_evolution_status()
      |> load_safety_status()
      |> put_flash(:error, "EMERGENCY ROLLBACK ACTIVATED - System in safe mode")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:containment_activated, level, _timestamp}, socket) do
    socket =
      socket
      |> load_safety_status()
      |> put_flash(:error, "CONTAINMENT ACTIVATED - Level #{level}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:model_training_completed, _results, _timestamp}, socket) do
    socket =
      socket
      |> load_prediction_status()
      |> put_flash(:info, "Model training completed successfully")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:model_training_failed, reason, _timestamp}, socket) do
    socket = put_flash(socket, :error, "Model training failed: #{inspect(reason)}")
    {:noreply, socket}
  end

  # === Private Functions - Data Loading ===

  defp load_evolution_status(socket) do
    try do
      status = EvolutionEngine.get_evolution_status()
      assign(socket, :evolution_status, status)
    rescue
      _error ->
        assign(socket, :evolution_status, %{
          status: :unavailable,
          generation: 20,
          continuous_mode: false,
          emergency_stop_active: false,
          uptime_seconds: 0
        })
    end
  end

  defp load_trinity_status(socket) do
    try do
      status = TrinityGateEvolution.get_gate_status()
      assign(socket, :trinity_status, status)
    rescue
      _error ->
        assign(socket, :trinity_status, %{
          structural: %{status: :unavailable},
          logical: %{status: :unavailable},
          formal: %{status: :unavailable},
          evolution: %{status: :unavailable},
          continuous_validation: false
        })
    end
  end

  defp load_safety_status(socket) do
    try do
      status = SafetyArchitecture.get_safety_status()
      assign(socket, :safety_status, status)
    rescue
      _error ->
        assign(socket, :safety_status, %{
          level: :unavailable,
          containment_level: 1,
          violations: [],
          monitoring_active: false,
          emergency_protocols_active: false,
          rollback_ready: false
        })
    end
  end

  defp load_prediction_status(socket) do
    try do
      status = PredictiveQuality.get_system_status()
      assign(socket, :prediction_status, status)
    rescue
      _error ->
        assign(socket, :prediction_status, %{
          continuous_monitoring: false,
          active_predictions: 0,
          alerts_count: 0,
          models: %{}
        })
    end
  end

  defp load_metrics(socket) do
    try do
      metrics = EvolutionEngine.get_metrics()
      assign(socket, :evolution_metrics, metrics)
    rescue
      _error ->
        assign(socket, :evolution_metrics, %{
          total_evolutions: 0,
          successful_evolutions: 0,
          success_rate: 0.0,
          emergency_stops: 0
        })
    end
  end

  # === Template Helpers ===

  defp status_indicator(status) do
    case status do
      :idle -> {"💤", "IDLE", "bg-gray-600"}
      :analyzing -> {"🔍", "ANALYZING", "bg-blue-600"}
      :evolving -> {"🚀", "EVOLVING", "bg-purple-600"}
      :validating -> {"🔍", "VALIDATING", "bg-yellow-600"}
      :completed -> {"✅", "COMPLETED", "bg-green-600"}
      :emergency_stopped -> {"🚨", "EMERGENCY STOPPED", "bg-red-600"}
      :unavailable -> {"❓", "UNAVAILABLE", "bg-gray-400"}
      _ -> {"❓", String.upcase(to_string(status)), "bg-gray-500"}
    end
  end

  defp safety_level_indicator(level) do
    case level do
      :safe -> {"✅", "SAFE", "bg-green-600"}
      :warning -> {"🟡", "WARNING", "bg-yellow-600"}
      :caution -> {"🟠", "CAUTION", "bg-orange-600"}
      :critical -> {"🔴", "CRITICAL", "bg-red-600"}
      :emergency -> {"🚨", "EMERGENCY", "bg-red-800"}
      :unavailable -> {"❓", "UNAVAILABLE", "bg-gray-400"}
      _ -> {"❓", String.upcase(to_string(level)), "bg-gray-500"}
    end
  end

  defp gate_status_indicator(status) do
    case status do
      :passed -> {"✅", "PASSED", "text-green-400"}
      :failed -> {"❌", "FAILED", "text-red-400"}
      :warning -> {"⚠️", "WARNING", "text-yellow-400"}
      :not_tested -> {"❓", "NOT TESTED", "text-gray-400"}
      :unavailable -> {"❓", "UNAVAILABLE", "text-gray-400"}
      _ -> {"❓", String.upcase(to_string(status)), "text-gray-400"}
    end
  end

  defp format_percentage(value) when is_float(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp format_percentage(_), do: "N/A"

  defp format_uptime(seconds) when is_integer(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    days = div(hours, 24)
    remaining_hours = rem(hours, 24)

    cond do
      days > 0 -> "#{days}d #{remaining_hours}h"
      hours > 0 -> "#{hours}h #{minutes}m"
      true -> "#{minutes}m"
    end
  end

  defp format_uptime(_), do: "N/A"

  defp format_timestamp(timestamp) do
    case timestamp do
      %DateTime{} ->
        Calendar.strftime(timestamp, "%H:%M:%S")
      _ ->
        "N/A"
    end
  end
end