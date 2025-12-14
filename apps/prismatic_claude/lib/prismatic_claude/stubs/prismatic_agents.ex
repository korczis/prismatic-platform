# Stub modules for Prismatic.Agents.* to resolve compilation warnings
# Only compile if the real modules are not available

unless Code.ensure_loaded?(Prismatic.Agents.Mendel) do
  defmodule Prismatic.Agents.Mendel do
    @moduledoc """
    Stub implementation for Prismatic.Agents.Mendel.
    """

    @compile {:autoload, false}

    def get_state() do
      %{status: :stub, generation: 0, population_size: 0}
    end

    def get_current_config() do
      %{mutation_rate: 0.0, crossover_rate: 0.0}
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Agents.Registry) do
  defmodule Prismatic.Agents.Registry do
    @moduledoc """
    Stub implementation for Prismatic.Agents.Registry.
    """

    @compile {:autoload, false}

    def get_agent(_agent_id) do
      {:error, :not_found}
    end

    def list_agents() do
      []
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Agents.Runtime.AgentCoordinator) do
  defmodule Prismatic.Agents.Runtime.AgentCoordinator do
    @moduledoc """
    Stub implementation for Prismatic.Agents.Runtime.AgentCoordinator.
    """

    @compile {:autoload, false}

    def start_agent(_agent_spec) do
      {:error, :not_implemented}
    end
  end
end

unless Code.ensure_loaded?(Prismatic.Agents.Runtime.EnhancedAgent) do
  defmodule Prismatic.Agents.Runtime.EnhancedAgent do
    @moduledoc """
    Stub implementation for Prismatic.Agents.Runtime.EnhancedAgent.
    """

    @compile {:autoload, false}

    def execute_task(_agent_pid, _task) do
      {:error, :not_implemented}
    end
  end
end


