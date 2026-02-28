# Stub module for PrismaticAgents.Orchestrator to resolve compilation warnings
# Only compile if the real module is not available

unless Code.ensure_loaded?(PrismaticAgents.Orchestrator) do
  defmodule PrismaticAgents.Orchestrator do
    @moduledoc """
    Stub implementation for PrismaticAgents.Orchestrator.

    This module exists solely to resolve compilation warnings.
    All functions return appropriate stub responses.
    """

    @compile {:autoload, false}

    def get_health_metrics() do
      %{
        status: :stub,
        agents_running: 0,
        memory_usage: 0,
        cpu_usage: 0.0
      }
    end

    def start_run(_agent_id, _config, _opts \\ []) do
      {:ok, "stub-run-id-#{:erlang.unique_integer([:positive])}"}
    end

    def enqueue_step(_run_id, _agent_id, _step_config, _opts \\ []) do
      {:ok, "stub-step-id-#{:erlang.unique_integer([:positive])}"}
    end
  end
end
