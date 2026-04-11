defmodule Sparkline.Billing.Telemetry.PaymentMetrics do
  @moduledoc """
  Production-grade telemetry and monitoring for payment system.

  Tracks all critical payment events with Prometheus-compatible metrics:
  - Webhook processing (success/failure/latency)
  - Credit application (success/failure)
  - Payment intents (created/credited/failed)
  - Error rates and types
  - Performance metrics
  """

  use GenServer
  require Logger

  # Metric names following Prometheus conventions
  @webhook_counter [:sparkline, :webhook, :processed]
  @webhook_duration [:sparkline, :webhook, :duration]
  @webhook_error [:sparkline, :webhook, :error]
  @credit_applied [:sparkline, :billing, :credit, :applied]
  @credit_failed [:sparkline, :billing, :credit, :failed]
  @payment_intent_created [:sparkline, :payment_intent, :created]
  @payment_intent_credited [:sparkline, :payment_intent, :credited]
  @payment_intent_failed [:sparkline, :payment_intent, :failed]

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    # Attach telemetry handlers
    attach_handlers()

    # Initialize metrics state
    state = %{
      webhook_count: 0,
      webhook_errors: 0,
      credits_applied: 0,
      credits_failed: 0,
      payment_intents_created: 0,
      payment_intents_credited: 0,
      payment_intents_failed: 0,
      last_error: nil,
      last_success: nil
    }

    {:ok, state}
  end

  # Public API

  @doc """
  Records webhook processing event.
  """
  def record_webhook_processed(event_type, provider, status, duration_ms) do
    metadata = %{
      event_type: event_type,
      provider: provider,
      status: status
    }

    :telemetry.execute(@webhook_counter, %{count: 1}, metadata)
    :telemetry.execute(@webhook_duration, %{milliseconds: duration_ms}, metadata)

    if status != :success do
      :telemetry.execute(@webhook_error, %{count: 1}, metadata)
    end
  end

  @doc """
  Records credit application event.
  """
  def record_credit_applied(workspace_id, credits, balance) do
    :telemetry.execute(
      @credit_applied,
      %{
        count: 1,
        credits: credits,
        balance: Decimal.to_float(balance)
      },
      %{workspace_id: workspace_id}
    )
  end

  @doc """
  Records credit application failure.
  """
  def record_credit_failed(workspace_id, reason) do
    :telemetry.execute(
      @credit_failed,
      %{count: 1},
      %{
        workspace_id: workspace_id,
        reason: inspect(reason)
      }
    )
  end

  @doc """
  Records payment intent creation.
  """
  def record_payment_intent_created(intent_id, provider, product_id, credits) do
    :telemetry.execute(
      @payment_intent_created,
      %{count: 1, credits: credits},
      %{
        intent_id: intent_id,
        provider: provider,
        product_id: product_id
      }
    )
  end

  @doc """
  Records payment intent credited.
  """
  def record_payment_intent_credited(intent_id, credits, duration_ms) do
    :telemetry.execute(
      @payment_intent_credited,
      %{
        count: 1,
        credits: credits,
        duration_ms: duration_ms
      },
      %{intent_id: intent_id}
    )
  end

  @doc """
  Records payment intent failure.
  """
  def record_payment_intent_failed(intent_id, reason) do
    :telemetry.execute(
      @payment_intent_failed,
      %{count: 1},
      %{
        intent_id: intent_id,
        reason: inspect(reason)
      }
    )
  end

  @doc """
  Gets current metrics snapshot.
  """
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 15_000)
  end

  @doc """
  Gets health status for monitoring.
  """
  def health_check do
    metrics = get_metrics()

    cond do
      metrics.webhook_errors > 10 ->
        {:error, "High webhook error rate: #{metrics.webhook_errors}"}

      metrics.credits_failed > 5 ->
        {:error, "Credit application failures: #{metrics.credits_failed}"}

      true ->
        {:ok,
         %{
           status: :healthy,
           webhooks_processed: metrics.webhook_count,
           credits_applied: metrics.credits_applied,
           last_success: metrics.last_success
         }}
    end
  end

  # GenServer callbacks

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    new_state = update_state(state, event_name, measurements, metadata)
    {:noreply, new_state}
  end

  @impl true
  def terminate(_reason, _state) do
    # Detach all telemetry handlers on shutdown
    detach_handlers()
    :ok
  end

  # Private functions

  defp detach_handlers do
    events = [
      @webhook_counter,
      @webhook_error,
      @credit_applied,
      @credit_failed,
      @payment_intent_created,
      @payment_intent_credited,
      @payment_intent_failed
    ]

    Enum.each(events, fn event ->
      handler_id = "#{__MODULE__}-#{inspect(event)}"
      _ = :telemetry.detach(handler_id)
    end)
  end

  defp attach_handlers do
    events = [
      @webhook_counter,
      @webhook_error,
      @credit_applied,
      @credit_failed,
      @payment_intent_created,
      @payment_intent_credited,
      @payment_intent_failed
    ]

    # Pass GenServer pid as config so the module function can route events
    genserver_pid = self()

    Enum.each(events, fn event ->
      handler_id = "#{__MODULE__}-#{inspect(event)}"

      # Detach existing handler to avoid duplicate attachment errors on restart
      _ = :telemetry.detach(handler_id)

      # Use module function reference with pid in config to avoid local function penalty
      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_telemetry_event/4,
        %{genserver_pid: genserver_pid}
      )
    end)
  end

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, %{genserver_pid: pid}) do
    send(pid, {:telemetry_event, event_name, measurements, metadata})
  end

  defp update_state(state, @webhook_counter, _measurements, _metadata) do
    state
    |> Map.update!(:webhook_count, &(&1 + 1))
    |> Map.put(:last_success, DateTime.utc_now())
  end

  defp update_state(state, @webhook_error, _measurements, metadata) do
    state
    |> Map.update!(:webhook_errors, &(&1 + 1))
    |> Map.put(:last_error, {DateTime.utc_now(), metadata})
  end

  defp update_state(state, @credit_applied, measurements, _metadata) do
    state
    |> Map.update!(:credits_applied, &(&1 + measurements.credits))
  end

  defp update_state(state, @credit_failed, _measurements, _metadata) do
    Map.update!(state, :credits_failed, &(&1 + 1))
  end

  defp update_state(state, @payment_intent_created, _measurements, _metadata) do
    Map.update!(state, :payment_intents_created, &(&1 + 1))
  end

  defp update_state(state, @payment_intent_credited, _measurements, _metadata) do
    Map.update!(state, :payment_intents_credited, &(&1 + 1))
  end

  defp update_state(state, @payment_intent_failed, _measurements, _metadata) do
    Map.update!(state, :payment_intents_failed, &(&1 + 1))
  end

  defp update_state(state, _event, _measurements, _metadata) do
    state
  end
end
