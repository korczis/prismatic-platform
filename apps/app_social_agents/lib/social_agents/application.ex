defmodule AppSocialAgents.Application do
  @moduledoc """
  OTP Application behavior for the AppSocialAgents platform.

  This module implements the Application behavior and manages the supervision
  tree for all AppSocialAgents components, ensuring fault-tolerant agent lifecycle
  management and coordinated startup/shutdown procedures.

  ## Supervision Strategy

  Uses `:one_for_one` supervision strategy where each child process is
  independently supervised. If one child crashes, only that child is restarted,
  preventing cascading failures across the agent system.

  ## Supervised Processes

  Currently implements a minimal supervisor setup. Future enhancements may include:

  - Agent registry for centralized agent lifecycle management
  - Coordination infrastructure for cross-agent communication
  - PubSub communication layer for event distribution
  - Agent pool supervisor for resource-aware agent spawning

  ## Application Lifecycle

  1. **Startup**: Called automatically by OTP when the application starts
  2. **Runtime**: Supervisor monitors all child processes
  3. **Shutdown**: Graceful termination of all supervised processes

  ## Configuration

  Application configuration is loaded from `config/config.exs`:

      config :social_agents,
        supervision_strategy: :one_for_one,
        max_restarts: 3,
        max_seconds: 5

  ## See Also

  - [Elixir Application Documentation](https://hexdocs.pm/elixir/Application.html)
  - [Supervisor Documentation](https://hexdocs.pm/elixir/Supervisor.html)
  - `AppSocialAgents` - Main API module
  """

  use Application

  @doc """
  Starts the AppSocialAgents application supervisor and all child processes.

  This callback is invoked automatically by the OTP application controller
  when the AppSocialAgents application starts. It initializes the supervision
  tree with all required components for agent coordination.

  ## Parameters

  - `type` - Application start type (`:normal`, `:takeover`, `:failover`)
  - `args` - Application start arguments (typically empty list)

  ## Returns

  - `{:ok, pid}` - Successfully started supervisor with supervisor PID
  - `{:ok, pid, state}` - Supervisor started with initial state
  - `{:error, reason}` - Startup failed with error reason

  ## Supervision Tree

  ```
  AppSocialAgents.Supervisor (:one_for_one)
  └── (minimal setup - children can be added as agent coordination requirements emerge)
  ```

  ## Examples

      # Application started automatically by OTP
      # Typically not called directly, but can be used for testing:
      {:ok, pid} = AppSocialAgents.Application.start(:normal, [])

  ## Side Effects

  - Starts OTP supervisor process
  - Registers supervisor with name `AppSocialAgents.Supervisor`
  - Initializes supervision tree for agent infrastructure

  ## Error Handling

  If startup fails, OTP will:
  1. Log the error
  2. Terminate the application
  3. Optionally restart based on application configuration

  ## History

  - **v1.0.0**: Initial minimal supervisor structure
  - Future: Will include agent pool, registry, and coordination components
  """
  @impl true
  @spec start(Application.start_type(), term()) ::
          {:ok, pid()}
          | {:ok, pid(), Application.state()}
          | {:error, term()}
  def start(_type, _args) do
    # ARCHER SUPREME HAWKEYE_MODE: Skip social agents in lightweight mode
    if System.get_env("PRISMATIC_MODE") == "hawkeye" do
      require Logger
      Logger.info("HAWKEYE_MODE: Skipping AppSocialAgents - not needed for Visitor Intelligence")
      # Return minimal supervisor instead of :ignore to keep Mix happy
      Supervisor.start_link([], strategy: :one_for_one, name: AppSocialAgents.Supervisor)
    else
      children = [
        # Starts a worker by calling: AppSocialAgents.Worker.start_link(arg)
        # {AppSocialAgents.Worker, arg}
      ]

      # See https://hexdocs.pm/elixir/Supervisor.html
      # for other strategies and supported options
      opts = [strategy: :one_for_one, name: AppSocialAgents.Supervisor]
      Supervisor.start_link(children, opts)
    end
  end
end
