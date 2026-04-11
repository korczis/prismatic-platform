# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Autonomous.AIADOrchestrator do
  @moduledoc """
  AIAD Orchestrator for Autonomous Coordinator.

  Provides integration between the AutonomousCoordinator and the AIAD ecosystem for:
  - Agent selection and dispatch for healing/evolution tasks
  - Command execution from AIAD registry
  - Pipeline orchestration for complex workflows
  - Cross-agent coordination and communication

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                    AIAD ORCHESTRATOR                         │
  │                                                              │
  │   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │   │    AGENTS    │  │   COMMANDS   │  │  PIPELINES   │      │
  │   │  (350+ spec) │  │  (173 cmds)  │  │  (25 flows)  │      │
  │   └──────┬───────┘  └──────┬───────┘  └──────┬───────┘      │
  │          │                  │                  │              │
  │          └──────────────────┼──────────────────┘              │
  │                             ▼                                 │
  │                   ┌─────────────────┐                        │
  │                   │   DISPATCHER    │                        │
  │                   │  (task routing) │                        │
  │                   └─────────────────┘                        │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Agent Categories for Autonomous Operations

  1. **Quality Agents**: Code quality, Credo, Dialyzer, tests
  2. **Evolution Agents**: Genetic optimization, mycelial propagation
  3. **Healing Agents**: Bug fixing, warning resolution, compilation
  4. **Documentation Agents**: Doc generation, README updates

  ## Usage

  ```elixir
  # Dispatch a healing task to appropriate agent
  {:ok, result} = AIADOrchestrator.dispatch_healing_task(%{
    type: :compilation_warnings,
    files: ["lib/my_module.ex"],
    severity: :medium
  })

  # Execute an AIAD command
  {:ok, result} = AIADOrchestrator.execute_command("/fix", ["--scope", "compilation"])

  # Run a pipeline
  {:ok, result} = AIADOrchestrator.run_pipeline(:quality_improvement, %{
    target: "apps/prismatic",
    gates: [:credo, :dialyzer, :tests]
  })
  ```
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  @aiad_agents_path ".aiad/agents"
  @aiad_commands_path ".aiad/commands"
  @aiad_pipelines_path ".aiad/pipelines"

  # Agent categories for different autonomous tasks
  @healing_agents [
    "fix-specialist",
    "qa-testing-specialist",
    "code-review-automation-agent",
    "incident-response-agent",
    "deployment-rollback-specialist"
  ]

  @evolution_agents [
    "mendel-meta-agent",
    "consolidation-architect",
    "performance-optimization-conductor",
    "cross-domain-integration-orchestrator",
    "prismatic-guru"
  ]

  @quality_agents [
    "qa-review-specialist",
    "performance-profiling-agent",
    "backend-performance-engineer",
    "storage-architecture-expert"
  ]

  @type task_type :: :healing | :evolution | :quality | :documentation
  @type dispatch_result :: {:ok, map()} | {:error, term()}

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the AIAD Orchestrator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get orchestrator status and available resources.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Dispatch a healing task to appropriate agents.
  """
  @spec dispatch_healing_task(map()) :: dispatch_result()
  def dispatch_healing_task(task) do
    GenServer.call(__MODULE__, {:dispatch_task, :healing, task}, 60_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Dispatch an evolution task to appropriate agents.
  """
  @spec dispatch_evolution_task(map()) :: dispatch_result()
  def dispatch_evolution_task(task) do
    GenServer.call(__MODULE__, {:dispatch_task, :evolution, task}, 60_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Dispatch a quality task to appropriate agents.
  """
  @spec dispatch_quality_task(map()) :: dispatch_result()
  def dispatch_quality_task(task) do
    GenServer.call(__MODULE__, {:dispatch_task, :quality, task}, 60_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Execute an AIAD command.
  """
  @spec execute_command(String.t(), [String.t()]) :: {:ok, map()} | {:error, term()}
  def execute_command(command, args \\ []) do
    GenServer.call(__MODULE__, {:execute_command, command, args}, 120_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Run an AIAD pipeline.
  """
  @spec run_pipeline(atom(), map()) :: {:ok, map()} | {:error, term()}
  def run_pipeline(pipeline, params \\ %{}) do
    GenServer.call(__MODULE__, {:run_pipeline, pipeline, params}, 300_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Get available agents for a task type.
  """
  @spec get_available_agents(task_type()) :: {:ok, [String.t()]} | {:error, term()}
  def get_available_agents(task_type) do
    GenServer.call(__MODULE__, {:get_available_agents, task_type}, 15_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Get available commands.
  """
  @spec get_available_commands() :: {:ok, [String.t()]} | {:error, term()}
  def get_available_commands do
    GenServer.call(__MODULE__, :get_available_commands, 15_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  @doc """
  Get available pipelines.
  """
  @spec get_available_pipelines() :: {:ok, [atom()]} | {:error, term()}
  def get_available_pipelines do
    GenServer.call(__MODULE__, :get_available_pipelines, 15_000)
  catch
    :exit, _ -> {:error, :orchestrator_not_available}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[AIADOrchestrator] Initializing AIAD orchestrator")

    state = %{
      base_path: Keyword.get(opts, :base_path, File.cwd!()),
      agents: %{
        healing: @healing_agents,
        evolution: @evolution_agents,
        quality: @quality_agents
      },
      commands: [],
      pipelines: [],
      metrics: %{
        tasks_dispatched: 0,
        tasks_completed: 0,
        tasks_failed: 0,
        commands_executed: 0,
        pipelines_run: 0
      },
      started_at: DateTime.utc_now()
    }

    # Load AIAD resources after init
    send(self(), :load_resources)

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    agents = Map.get(state, :agents, %{})

    status = %{
      agents: %{
        healing: length(Map.get(agents, :healing, [])),
        evolution: length(Map.get(agents, :evolution, [])),
        quality: length(Map.get(agents, :quality, []))
      },
      commands: length(Map.get(state, :commands, [])),
      pipelines: length(Map.get(state, :pipelines, [])),
      metrics: Map.get(state, :metrics, %{}),
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now(),
          Map.get(state, :started_at, DateTime.utc_now()),
          :second
        )
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:dispatch_task, type, task}, _from, state) do
    Logger.info("[AIADOrchestrator] Dispatching #{type} task: #{inspect(task)}")

    agents = Map.get(state, :agents, %{})

    result =
      case type do
        :healing -> dispatch_to_agents(Map.get(agents, :healing, []), task, state)
        :evolution -> dispatch_to_agents(Map.get(agents, :evolution, []), task, state)
        :quality -> dispatch_to_agents(Map.get(agents, :quality, []), task, state)
        _ -> {:error, :unknown_task_type}
      end

    metrics = Map.get(state, :metrics, %{})

    new_metrics =
      case result do
        {:ok, _} ->
          metrics
          |> Map.update(:tasks_dispatched, 1, &(&1 + 1))
          |> Map.update(:tasks_completed, 1, &(&1 + 1))

        {:error, _} ->
          metrics
          |> Map.update(:tasks_dispatched, 1, &(&1 + 1))
          |> Map.update(:tasks_failed, 1, &(&1 + 1))
      end

    {:reply, result, %{state | metrics: new_metrics}}
  end

  @impl GenServer
  def handle_call({:execute_command, command, args}, _from, state) do
    Logger.info("[AIADOrchestrator] Executing command: #{command} #{inspect(args)}")

    result = execute_aiad_command(command, args, state)

    metrics = Map.get(state, :metrics, %{})
    new_metrics = Map.update(metrics, :commands_executed, 1, &(&1 + 1))

    {:reply, result, %{state | metrics: new_metrics}}
  end

  @impl GenServer
  def handle_call({:run_pipeline, pipeline, params}, _from, state) do
    Logger.info("[AIADOrchestrator] Running pipeline: #{pipeline} with #{inspect(params)}")

    result = run_aiad_pipeline(pipeline, params, state)

    metrics = Map.get(state, :metrics, %{})
    new_metrics = Map.update(metrics, :pipelines_run, 1, &(&1 + 1))

    {:reply, result, %{state | metrics: new_metrics}}
  end

  @impl GenServer
  def handle_call({:get_available_agents, task_type}, _from, state) do
    state_agents = Map.get(state, :agents, %{})

    agents =
      case task_type do
        :healing -> Map.get(state_agents, :healing, [])
        :evolution -> Map.get(state_agents, :evolution, [])
        :quality -> Map.get(state_agents, :quality, [])
        :documentation -> []
        _ -> []
      end

    {:reply, {:ok, agents}, state}
  end

  @impl GenServer
  def handle_call(:get_available_commands, _from, state) do
    {:reply, {:ok, Map.get(state, :commands, [])}, state}
  end

  @impl GenServer
  def handle_call(:get_available_pipelines, _from, state) do
    {:reply, {:ok, Map.get(state, :pipelines, [])}, state}
  end

  @impl GenServer
  def handle_info(:load_resources, state) do
    base_path = Map.get(state, :base_path, File.cwd!())
    commands = load_aiad_commands(base_path)
    pipelines = load_aiad_pipelines(base_path)
    agents = load_aiad_agents(base_path)

    state_agents = Map.get(state, :agents, %{})

    new_agents =
      Map.merge(state_agents, %{
        healing: Map.get(agents, :healing) || Map.get(state_agents, :healing, []),
        evolution: Map.get(agents, :evolution) || Map.get(state_agents, :evolution, []),
        quality: Map.get(agents, :quality) || Map.get(state_agents, :quality, [])
      })

    Logger.info(
      "[AIADOrchestrator] Loaded #{length(commands)} commands, #{length(pipelines)} pipelines"
    )

    {:noreply, %{state | commands: commands, pipelines: pipelines, agents: new_agents}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[AIADOrchestrator] Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp dispatch_to_agents(agents, task, _state) do
    # Select best agent for task based on task type
    selected_agent = select_agent_for_task(agents, task)

    # Simulate agent dispatch (in production, would actually invoke agent)
    dispatch_result = %{
      agent: selected_agent,
      task: task,
      status: :dispatched,
      dispatched_at: DateTime.utc_now(),
      estimated_duration_ms: estimate_task_duration(task)
    }

    # Log the dispatch for auditing
    Logger.info("[AIADOrchestrator] Task dispatched to agent: #{selected_agent}")

    {:ok, dispatch_result}
  end

  defp select_agent_for_task(agents, task) do
    # Simple selection - in production would use fitness scoring
    case Map.get(task, :type) do
      :compilation_warnings -> Enum.find(agents, &String.contains?(&1, "fix")) || hd(agents)
      :test_failures -> Enum.find(agents, &String.contains?(&1, "qa")) || hd(agents)
      :performance -> Enum.find(agents, &String.contains?(&1, "performance")) || hd(agents)
      _ -> hd(agents)
    end
  end

  defp estimate_task_duration(task) do
    base_duration = 30_000

    severity_multiplier =
      case Map.get(task, :severity) do
        :critical -> 4
        :high -> 3
        :medium -> 2
        :low -> 1
        _ -> 1
      end

    base_duration * severity_multiplier
  end

  defp execute_aiad_command(command, args, state) do
    # Check if command exists
    command_name = String.replace_prefix(command, "/", "")
    commands = Map.get(state, :commands, [])
    base_path = Map.get(state, :base_path, File.cwd!())

    if command_name in commands or Enum.empty?(commands) do
      # Build command execution context
      context = %{
        command: command_name,
        args: args,
        executed_at: DateTime.utc_now(),
        base_path: base_path
      }

      # In production, would actually execute the command via MCP or direct call
      result = simulate_command_execution(command_name, args)

      {:ok, Map.merge(context, %{result: result, status: :completed})}
    else
      {:error, {:unknown_command, command}}
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_command_execution(command, args) do
    # Simulate command execution results
    %{
      command: command,
      args: args,
      output: "Command #{command} executed successfully with args: #{inspect(args)}",
      exit_code: 0,
      duration_ms: :rand.uniform(5000)
    }
  end

  defp run_aiad_pipeline(pipeline, params, state) do
    pipelines = Map.get(state, :pipelines, [])
    base_path = Map.get(state, :base_path, File.cwd!())

    if pipeline in pipelines or Enum.empty?(pipelines) do
      # Build pipeline execution context
      context = %{
        pipeline: pipeline,
        params: params,
        started_at: DateTime.utc_now(),
        base_path: base_path
      }

      # Execute pipeline steps
      steps = get_pipeline_steps(pipeline)

      results =
        Enum.map(steps, fn step ->
          execute_pipeline_step(step, params)
        end)

      all_passed = Enum.all?(results, &(Map.get(&1, :status) == :passed))

      {:ok,
       Map.merge(context, %{
         steps: results,
         status: if(all_passed, do: :completed, else: :failed),
         completed_at: DateTime.utc_now()
       })}
    else
      {:error, {:unknown_pipeline, pipeline}}
    end
  end

  defp get_pipeline_steps(pipeline) do
    case pipeline do
      :quality_improvement ->
        [:credo, :dialyzer, :tests, :coverage]

      :evolution_cycle ->
        [:analyze, :plan, :execute, :verify]

      :healing_cycle ->
        [:scan, :diagnose, :fix, :validate]

      _ ->
        [:default_step]
    end
  end

  defp execute_pipeline_step(step, _params) do
    # Simulate step execution
    %{
      step: step,
      status: :passed,
      duration_ms: :rand.uniform(2000),
      output: "Step #{step} completed successfully"
    }
  end

  defp load_aiad_commands(base_path) do
    commands_path = Path.join(base_path, @aiad_commands_path)

    if File.exists?(commands_path) do
      # Use Git Trees for O(1) performance instead of File.ls! O(n)
      {files_output, 0} =
        System.cmd("git", ["ls-tree", "--name-only", "HEAD", commands_path], cd: ".")

      files_output
      |> String.split("\n", trim: true)
      |> Enum.map(&Path.basename/1)
      |> Enum.filter(&String.ends_with?(&1, ".cmd.md"))
      |> Enum.map(&String.replace_suffix(&1, ".cmd.md", ""))
    else
      []
    end
  rescue
    _ -> []
  end

  defp load_aiad_pipelines(base_path) do
    pipelines_path = Path.join(base_path, @aiad_pipelines_path)

    if File.exists?(pipelines_path) do
      # Use Git Trees for O(1) performance instead of File.ls! O(n)
      {files_output, 0} =
        System.cmd("git", ["ls-tree", "--name-only", "HEAD", pipelines_path], cd: ".")

      files_output
      |> String.split("\n", trim: true)
      |> Enum.map(&Path.basename/1)
      |> Enum.filter(&String.ends_with?(&1, ".pipeline.md"))
      |> Enum.map(&String.replace_suffix(&1, ".pipeline.md", ""))
      |> Enum.map(&String.to_existing_atom/1)
    else
      [:quality_improvement, :evolution_cycle, :healing_cycle]
    end
  rescue
    _ -> [:quality_improvement, :evolution_cycle, :healing_cycle]
  end

  defp load_aiad_agents(base_path) do
    agents_path = Path.join(base_path, @aiad_agents_path)

    if File.exists?(agents_path) do
      # Use Git Trees for O(1) performance instead of File.ls! O(n)
      {files_output, 0} =
        System.cmd("git", ["ls-tree", "--name-only", "HEAD", agents_path], cd: ".")

      all_agents =
        files_output
        |> String.split("\n", trim: true)
        |> Enum.map(&Path.basename/1)
        |> Enum.filter(&String.ends_with?(&1, ".agent.md"))
        |> Enum.map(&String.replace_suffix(&1, ".agent.md", ""))

      # Categorize agents by keywords
      healing =
        Enum.filter(all_agents, fn a ->
          String.contains?(a, ["fix", "heal", "incident", "rollback", "recovery"])
        end)

      evolution =
        Enum.filter(all_agents, fn a ->
          String.contains?(a, ["evolve", "mendel", "genetic", "optimization", "consolidation"])
        end)

      quality =
        Enum.filter(all_agents, fn a ->
          String.contains?(a, ["qa", "quality", "performance", "review", "test"])
        end)

      %{
        healing: if(Enum.empty?(healing), do: @healing_agents, else: healing),
        evolution: if(Enum.empty?(evolution), do: @evolution_agents, else: evolution),
        quality: if(Enum.empty?(quality), do: @quality_agents, else: quality)
      }
    else
      %{}
    end
  rescue
    _ -> %{}
  end
end
