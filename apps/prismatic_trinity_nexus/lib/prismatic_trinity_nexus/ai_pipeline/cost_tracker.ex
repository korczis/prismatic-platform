defmodule PrismaticTrinityNexus.AIPipeline.CostTracker do
  @moduledoc """
  AI API cost tracking and budget management for the analysis pipeline.

  Tracks per-model token usage and estimated costs, enforces configurable
  budget limits, and provides cost optimization recommendations.

  Pricing is based on per-1K-token rates for each supported model.
  Budget enforcement can operate in `:warn` or `:block` mode.
  """

  use GenServer
  require Logger

  @pricing_per_1k_tokens %{
    claude_opus: %{input: 0.015, output: 0.075},
    claude_sonnet: %{input: 0.003, output: 0.015},
    gpt4: %{input: 0.03, output: 0.06},
    gpt4_turbo: %{input: 0.01, output: 0.03},
    ollama: %{input: 0.0, output: 0.0}
  }

  @default_budget_usd 100.0
  @budget_warning_threshold 0.8
  @reset_interval 86_400_000

  defstruct [
    :usage_by_model,
    :usage_by_investigation,
    :daily_budget_usd,
    :budget_mode,
    :period_start,
    :cost_history
  ]

  # --- Public API ---

  @doc """
  Records token usage for an AI model call.

  Calculates cost and updates all tracking accumulators.
  Returns `{:ok, cost_usd}` or `{:error, :budget_exceeded}` if in block mode.
  """
  @spec record_usage(atom(), non_neg_integer(), non_neg_integer(), String.t()) ::
          {:ok, float()} | {:error, :budget_exceeded}
  def record_usage(model, input_tokens, output_tokens, investigation_id \\ "global") do
    GenServer.call(__MODULE__, {:record_usage, model, input_tokens, output_tokens, investigation_id})
  end

  @doc """
  Checks whether the current budget allows a request for the given model.

  Estimates cost based on average token usage for the model and returns
  `:ok` or `{:error, :budget_exceeded, remaining_usd}`.
  """
  @spec check_budget(atom()) :: :ok | {:error, :budget_exceeded, float()}
  def check_budget(model) do
    GenServer.call(__MODULE__, {:check_budget, model})
  end

  @doc """
  Returns a detailed cost report for the current billing period.
  """
  @spec get_cost_report() :: map()
  def get_cost_report do
    GenServer.call(__MODULE__, :get_cost_report)
  end

  @doc """
  Returns cost breakdown for a specific investigation.
  """
  @spec get_investigation_cost(String.t()) :: map()
  def get_investigation_cost(investigation_id) do
    GenServer.call(__MODULE__, {:get_investigation_cost, investigation_id})
  end

  @doc """
  Updates the daily budget.
  """
  @spec set_budget(float(), atom()) :: :ok
  def set_budget(budget_usd, mode \\ :warn) when mode in [:warn, :block] do
    GenServer.call(__MODULE__, {:set_budget, budget_usd, mode})
  end

  @doc """
  Returns cost optimization recommendations based on usage patterns.
  """
  @spec get_optimization_recommendations() :: [map()]
  def get_optimization_recommendations do
    GenServer.call(__MODULE__, :get_recommendations)
  end

  # --- GenServer ---

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      usage_by_model: Enum.into(Map.keys(@pricing_per_1k_tokens), %{}, fn model ->
        {model, %{input_tokens: 0, output_tokens: 0, total_cost_usd: 0.0, request_count: 0}}
      end),
      usage_by_investigation: %{},
      daily_budget_usd: @default_budget_usd,
      budget_mode: :warn,
      period_start: DateTime.utc_now() |> DateTime.truncate(:second),
      cost_history: []
    }

    schedule_budget_reset()

    Logger.info(
      "CostTracker initialized: budget=$#{state.daily_budget_usd}/day mode=#{state.budget_mode}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:record_usage, model, input_tokens, output_tokens, investigation_id}, _from, state) do
    cost = calculate_cost(model, input_tokens, output_tokens)
    total_spent = current_total_spent(state)

    if state.budget_mode == :block and total_spent + cost > state.daily_budget_usd do
      Logger.warning("Budget exceeded: spent=$#{Float.round(total_spent, 4)} budget=$#{state.daily_budget_usd}")
      {:reply, {:error, :budget_exceeded}, state}
    else
      new_state = apply_usage(state, model, input_tokens, output_tokens, cost, investigation_id)

      new_total = current_total_spent(new_state)

      if new_total > state.daily_budget_usd * @budget_warning_threshold do
        Logger.warning(
          "Budget warning: #{Float.round(new_total / state.daily_budget_usd * 100, 1)}% " <>
            "used ($#{Float.round(new_total, 4)}/$#{state.daily_budget_usd})"
        )
      end

      {:reply, {:ok, cost}, new_state}
    end
  end

  @impl true
  def handle_call({:check_budget, model}, _from, state) do
    total_spent = current_total_spent(state)
    remaining = state.daily_budget_usd - total_spent

    estimated_cost = estimate_request_cost(model, state)

    result =
      if remaining >= estimated_cost do
        :ok
      else
        {:error, :budget_exceeded, Float.round(remaining, 4)}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_cost_report, _from, state) do
    total_spent = current_total_spent(state)

    report = %{
      period_start: state.period_start,
      period_current: DateTime.utc_now() |> DateTime.truncate(:second),
      budget_usd: state.daily_budget_usd,
      budget_mode: state.budget_mode,
      total_spent_usd: Float.round(total_spent, 6),
      budget_remaining_usd: Float.round(state.daily_budget_usd - total_spent, 6),
      budget_utilization_pct: Float.round(total_spent / max(state.daily_budget_usd, 0.01) * 100, 1),
      by_model: format_model_usage(state.usage_by_model),
      by_investigation: format_investigation_usage(state.usage_by_investigation),
      total_requests: total_request_count(state),
      total_tokens: total_token_count(state)
    }

    {:reply, report, state}
  end

  @impl true
  def handle_call({:get_investigation_cost, investigation_id}, _from, state) do
    inv_usage = Map.get(state.usage_by_investigation, investigation_id, %{
      total_cost_usd: 0.0,
      input_tokens: 0,
      output_tokens: 0,
      request_count: 0,
      models_used: %{}
    })

    {:reply, inv_usage, state}
  end

  @impl true
  def handle_call({:set_budget, budget_usd, mode}, _from, state) do
    Logger.info("Budget updated: $#{budget_usd}/day mode=#{mode}")
    {:reply, :ok, %{state | daily_budget_usd: budget_usd, budget_mode: mode}}
  end

  @impl true
  def handle_call(:get_recommendations, _from, state) do
    recommendations = generate_recommendations(state)
    {:reply, recommendations, state}
  end

  @impl true
  def handle_info(:reset_budget_period, state) do
    snapshot = %{
      period_start: state.period_start,
      period_end: DateTime.utc_now() |> DateTime.truncate(:second),
      total_spent_usd: current_total_spent(state),
      by_model: state.usage_by_model,
      total_requests: total_request_count(state)
    }

    new_history = [snapshot | Enum.take(state.cost_history, 29)]

    new_state = %{
      state
      | usage_by_model: Enum.into(Map.keys(@pricing_per_1k_tokens), %{}, fn model ->
          {model, %{input_tokens: 0, output_tokens: 0, total_cost_usd: 0.0, request_count: 0}}
        end),
        usage_by_investigation: %{},
        period_start: DateTime.utc_now() |> DateTime.truncate(:second),
        cost_history: new_history
    }

    Logger.info("Budget period reset. Previous period total: $#{Float.round(snapshot.total_spent_usd, 4)}")
    schedule_budget_reset()
    {:noreply, new_state}
  end

  # --- Private helpers ---

  @spec calculate_cost(atom(), non_neg_integer(), non_neg_integer()) :: float()
  defp calculate_cost(model, input_tokens, output_tokens) do
    pricing = Map.get(@pricing_per_1k_tokens, model, %{input: 0.01, output: 0.03})

    input_cost = input_tokens / 1000.0 * pricing.input
    output_cost = output_tokens / 1000.0 * pricing.output

    input_cost + output_cost
  end

  defp apply_usage(state, model, input_tokens, output_tokens, cost, investigation_id) do
    # Update model usage
    model_usage = Map.get(state.usage_by_model, model, %{
      input_tokens: 0, output_tokens: 0, total_cost_usd: 0.0, request_count: 0
    })

    updated_model = %{
      model_usage
      | input_tokens: model_usage.input_tokens + input_tokens,
        output_tokens: model_usage.output_tokens + output_tokens,
        total_cost_usd: model_usage.total_cost_usd + cost,
        request_count: model_usage.request_count + 1
    }

    new_model_usage = Map.put(state.usage_by_model, model, updated_model)

    # Update investigation usage
    inv_usage = Map.get(state.usage_by_investigation, investigation_id, %{
      total_cost_usd: 0.0,
      input_tokens: 0,
      output_tokens: 0,
      request_count: 0,
      models_used: %{}
    })

    model_inv_count = Map.get(inv_usage.models_used, model, 0)

    updated_inv = %{
      inv_usage
      | total_cost_usd: inv_usage.total_cost_usd + cost,
        input_tokens: inv_usage.input_tokens + input_tokens,
        output_tokens: inv_usage.output_tokens + output_tokens,
        request_count: inv_usage.request_count + 1,
        models_used: Map.put(inv_usage.models_used, model, model_inv_count + 1)
    }

    new_inv_usage = Map.put(state.usage_by_investigation, investigation_id, updated_inv)

    %{state | usage_by_model: new_model_usage, usage_by_investigation: new_inv_usage}
  end

  defp current_total_spent(state) do
    state.usage_by_model
    |> Enum.reduce(0.0, fn {_model, usage}, acc -> acc + usage.total_cost_usd end)
  end

  defp total_request_count(state) do
    state.usage_by_model
    |> Enum.reduce(0, fn {_model, usage}, acc -> acc + usage.request_count end)
  end

  defp total_token_count(state) do
    state.usage_by_model
    |> Enum.reduce(%{input: 0, output: 0}, fn {_model, usage}, acc ->
      %{
        input: acc.input + usage.input_tokens,
        output: acc.output + usage.output_tokens
      }
    end)
  end

  defp estimate_request_cost(model, state) do
    model_usage = Map.get(state.usage_by_model, model)

    if model_usage && model_usage.request_count > 0 do
      model_usage.total_cost_usd / model_usage.request_count
    else
      pricing = Map.get(@pricing_per_1k_tokens, model, %{input: 0.01, output: 0.03})
      pricing.input * 2.0 + pricing.output * 1.0
    end
  end

  defp format_model_usage(usage_by_model) do
    Enum.into(usage_by_model, %{}, fn {model, usage} ->
      {model, %{
        input_tokens: usage.input_tokens,
        output_tokens: usage.output_tokens,
        total_cost_usd: Float.round(usage.total_cost_usd, 6),
        request_count: usage.request_count,
        avg_cost_per_request:
          if(usage.request_count > 0,
            do: Float.round(usage.total_cost_usd / usage.request_count, 6),
            else: 0.0
          )
      }}
    end)
  end

  defp format_investigation_usage(usage_by_investigation) do
    usage_by_investigation
    |> Enum.sort_by(fn {_id, usage} -> usage.total_cost_usd end, :desc)
    |> Enum.take(20)
    |> Enum.into(%{}, fn {id, usage} ->
      {id, %{
        total_cost_usd: Float.round(usage.total_cost_usd, 6),
        request_count: usage.request_count,
        tokens: %{input: usage.input_tokens, output: usage.output_tokens}
      }}
    end)
  end

  defp generate_recommendations(state) do
    recommendations = []

    # Check for expensive model overuse
    recommendations =
      state.usage_by_model
      |> Enum.reduce(recommendations, fn {model, usage}, acc ->
        if model in [:claude_opus, :gpt4] and usage.request_count > 10 do
          cheaper_alt =
            if model == :claude_opus, do: :claude_sonnet, else: :gpt4_turbo

          potential_savings = usage.total_cost_usd * 0.6

          [%{
            type: :model_substitution,
            priority: :high,
            model: model,
            recommendation: "Consider using #{cheaper_alt} instead of #{model} for non-critical analyses",
            potential_savings_usd: Float.round(potential_savings, 4),
            current_requests: usage.request_count
          } | acc]
        else
          acc
        end
      end)

    # Check for ollama underutilization
    ollama_usage = get_in(state.usage_by_model, [:ollama, :request_count]) || 0
    total_requests = total_request_count(state)

    recommendations =
      if total_requests > 20 and ollama_usage / max(total_requests, 1) < 0.1 do
        [%{
          type: :local_model_usage,
          priority: :medium,
          recommendation:
            "Increase Ollama usage for data extraction and initial screening to reduce API costs",
          ollama_usage_pct: Float.round(ollama_usage / max(total_requests, 1) * 100, 1)
        } | recommendations]
      else
        recommendations
      end

    # Budget utilization warning
    total_spent = current_total_spent(state)

    recommendations =
      if total_spent > state.daily_budget_usd * 0.9 do
        [%{
          type: :budget_alert,
          priority: :critical,
          recommendation: "Daily budget nearly exhausted. Consider increasing budget or reducing request volume.",
          spent_usd: Float.round(total_spent, 4),
          budget_usd: state.daily_budget_usd,
          utilization_pct: Float.round(total_spent / state.daily_budget_usd * 100, 1)
        } | recommendations]
      else
        recommendations
      end

    Enum.sort_by(recommendations, fn r ->
      case r.priority do
        :critical -> 0
        :high -> 1
        :medium -> 2
        :low -> 3
      end
    end)
  end

  defp schedule_budget_reset do
    Process.send_after(self(), :reset_budget_period, @reset_interval)
  end
end
