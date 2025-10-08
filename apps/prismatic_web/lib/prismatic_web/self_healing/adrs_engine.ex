defmodule PrismaticWeb.SelfHealing.ADRSEngine do
  @moduledoc """
  Automated Decision & Response System (ADRS) for Prismatic.

  - Orchestrates intelligent, automated decisions and responses to system health, security, and operational events.
  - Integrates with the self-healing subsystem for closed-loop automation (diagnosis → decision → remediation).
  - Modular, extensible, and robust error handling.
  - Designed for maintainability and future extensibility.
  """

  require Logger

  @typedoc """
  ADRS decision module must implement the `decide/1` callback, which receives an event map and returns a decision struct.
  """
  @type decision_module :: module()

  @typedoc """
  ADRS response module must implement the `respond/1` callback, which receives a decision struct and returns a response result.
  """
  @type response_module :: module()

  @doc """
  Registry of decision modules. Add new modules to extend ADRS decision logic.
  """
  @decision_modules [
    __MODULE__.SystemHealthDecision,
    __MODULE__.SecurityEventDecision
    # Add more as needed
  ]

  @doc """
  Registry of response modules. Add new modules to extend ADRS response logic.
  """
  @response_modules [
    __MODULE__.SelfHealingResponse,
    __MODULE__.SecurityResponse
    # Add more as needed
  ]

  @doc """
  Entry point for ADRS event processing.
  Receives an event, runs decision logic, and orchestrates the appropriate response.
  Returns {:ok, response} or {:error, reason}.
  """
  def process_event(event) when is_map(event) do
    Logger.info("[ADRS] Processing event: #{inspect(event)}")

    with {:ok, decision, mod} <- run_decision_modules(event),
         {:ok, response, resp_mod} <- run_response_modules(decision) do
      Logger.info("[ADRS] Decision: #{inspect(decision)} by #{inspect(mod)}")
      Logger.info("[ADRS] Response: #{inspect(response)} by #{inspect(resp_mod)}")
      {:ok, response}
    else
      {:error, reason} ->
        Logger.error("[ADRS] Error in ADRS pipeline: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Runs all registered decision modules in order until one returns a valid decision.
  Returns {:ok, decision, module} or {:error, :no_decision}.
  """
  defp run_decision_modules(event) do
    Enum.reduce_while(@decision_modules, {:error, :no_decision}, fn mod, _acc ->
      try do
        case mod.decide(event) do
          {:ok, decision} -> {:halt, {:ok, decision, mod}}
          _ -> {:cont, {:error, :no_decision}}
        end
      rescue
        error ->
          Logger.error("[ADRS] Decision module #{inspect(mod)} failed: #{inspect(error)}")
          {:cont, {:error, error}}
      end
    end)
  end

  @doc """
  Runs all registered response modules in order until one handles the decision.
  Returns {:ok, response, module} or {:error, :no_response}.
  """
  defp run_response_modules(decision) do
    Enum.reduce_while(@response_modules, {:error, :no_response}, fn mod, _acc ->
      try do
        case mod.respond(decision) do
          {:ok, response} -> {:halt, {:ok, response, mod}}
          _ -> {:cont, {:error, :no_response}}
        end
      rescue
        error ->
          Logger.error("[ADRS] Response module #{inspect(mod)} failed: #{inspect(error)}")
          {:cont, {:error, error}}
      end
    end)
  end

  # --- Decision Modules ---

  defmodule SystemHealthDecision do
    @moduledoc """
    Decision logic for system health events.
    """
    @spec decide(map()) :: {:ok, map()} | :no_decision
    def decide(%{type: :system_health, status: status, issues: issues} = _event) do
      cond do
        status == :critical and length(issues) > 0 ->
          {:ok, %{action: :trigger_self_healing, issues: issues, reason: "Critical system health"}}

        status == :degraded and length(issues) > 0 ->
          {:ok, %{action: :monitor_and_alert, issues: issues, reason: "Degraded system health"}}

        true ->
          :no_decision
      end
    end

    def decide(_), do: :no_decision
  end

  defmodule SecurityEventDecision do
    @moduledoc """
    Decision logic for security events (stub for extensibility).
    """
    @spec decide(map()) :: {:ok, map()} | :no_decision
    def decide(%{type: :security_event, severity: sev, details: details}) do
      if sev in [:critical, :high] do
        {:ok, %{action: :trigger_security_response, details: details, reason: "High severity security event"}}
      else
        :no_decision
      end
    end

    def decide(_), do: :no_decision
  end

  # --- Response Modules ---

  defmodule SelfHealingResponse do
    @moduledoc """
    Response logic for self-healing actions.
    Integrates with the AutoHealer for closed-loop remediation.
    """
    alias PrismaticWeb.SelfHealing.AutoHealer

    @spec respond(map()) :: {:ok, map()} | :no_response
    def respond(%{action: :trigger_self_healing, issues: issues} = decision) do
      Logger.info("[ADRS] Initiating self-healing for issues: #{inspect(issues)}")
      result = AutoHealer.heal_issues(issues)
      {:ok, %{result: result, decision: decision}}
    end

    def respond(%{action: :monitor_and_alert, issues: issues} = decision) do
      Logger.info("[ADRS] Monitoring and alerting for issues: #{inspect(issues)}")
      # Placeholder: Integrate with alerting/monitoring system
      {:ok, %{alerted: true, decision: decision}}
    end

    def respond(_), do: :no_response
  end

  defmodule SecurityResponse do
    @moduledoc """
    Response logic for security events (stub for extensibility).
    """
    @spec respond(map()) :: {:ok, map()} | :no_response
    def respond(%{action: :trigger_security_response, details: details} = decision) do
      Logger.info("[ADRS] Triggering security response for: #{inspect(details)}")
      # Placeholder: Integrate with security orchestration system
      {:ok, %{security_action: :escalated, details: details, decision: decision}}
    end

    def respond(_), do: :no_response
  end
end
