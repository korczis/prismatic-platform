# TACH:EXEMPT - test helper module used by integration tests
defmodule PrismaticBrowserOrchestrator.Planners.Static do
  @moduledoc """
  Static planner that executes a pre-defined sequence of actions.

  Used for testing and deterministic task execution. Actions are provided
  upfront; the planner returns them in order, then `:done`.

  ## Usage

      # In test config or task metadata:
      config :prismatic_browser_orchestrator, :planner, PrismaticBrowserOrchestrator.Planners.Static

      # Pre-load actions via process dictionary (test usage):
      PrismaticBrowserOrchestrator.Planners.Static.set_actions([
        %Action{type: :click, target: target, reason: "click button"},
        %Action{type: :extract, target: target, reason: "get data"}
      ])
  """

  @behaviour PrismaticBrowserOrchestrator.Planner

  alias PrismaticBrowser.Types.Action

  @agent_name __MODULE__.ActionAgent

  @doc """
  Set the action sequence for the static planner.
  """
  @spec set_actions([Action.t()]) :: :ok
  def set_actions(actions) when is_list(actions) do
    ensure_agent()
    Agent.update(@agent_name, fn _ -> actions end)
    :ok
  end

  @doc """
  Reset the static planner.
  """
  @spec reset() :: :ok
  def reset do
    case Process.whereis(@agent_name) do
      nil -> :ok
      _pid -> Agent.update(@agent_name, fn _ -> [] end)
    end

    :ok
  end

  @impl true
  def plan(_context) do
    ensure_agent()

    Agent.get_and_update(@agent_name, fn
      [action | rest] -> {{:ok, action}, rest}
      [] -> {{:ok, %Action{type: :done, reason: "all planned actions completed"}}, []}
    end)
  end

  defp ensure_agent do
    case Process.whereis(@agent_name) do
      nil -> Agent.start_link(fn -> [] end, name: @agent_name)
      _pid -> :ok
    end
  end
end
