defmodule PrismaticNabla.Core.LevelCoordinator do
  @moduledoc """
  Orchestrates all nabla levels in the NABLA-Infinity framework.

  The LevelCoordinator manages the sequential and parallel execution of
  nabla levels, ensuring proper data flow between levels and handling
  dependencies.

  ## Level Flow

  ```
  Input -> Level 0 (Raw Perception)
       -> Level 1 (Belief Formation)
       -> Level 2 (Recursive Belief)
       -> Level 3 (Emotional Modulation)
       -> Level 4 (Contradiction Detection)
       -> Level 5 (Social Inference)
       -> Level 6 (Metacognitive Echo)
       -> Level 7 (Paradox Mapping)
       -> Level 8 (Ethical Resonance)
       -> Level 9 (Self-Modeling)
       -> Level 10 (Belief Decomposition)
       -> Level 11 (Pattern Recognition)
       -> Level 12 (Philosophical Override)
       -> Level 13 (Formal Validation - Lean4)
       -> Level Infinity (Recursive Convergence)
  ```
  """

  use GenServer

  alias PrismaticNabla.Core.{Blackboard, ConvergenceDetector, RecursionManager, SafetyGuards}
  alias PrismaticNabla.Levels
  alias PrismaticNabla.Types.EpistemicState

  require Logger

  @type level :: 0..13 | :infinity

  @type processing_result :: %{
          level: level(),
          output: term(),
          confidence: float(),
          duration_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type pipeline_result :: %{
          epistemic_state: EpistemicState.t(),
          level_results: %{level() => processing_result()},
          convergence_achieved: boolean(),
          total_duration_ms: non_neg_integer(),
          max_level_reached: level()
        }

  @level_modules %{
    0 => Levels.RawPerception,
    1 => Levels.BeliefFormation,
    2 => Levels.RecursiveBelief,
    3 => Levels.EmotionalModulation,
    4 => Levels.ContradictionDetection,
    5 => Levels.SocialInference,
    6 => Levels.MetacognitiveEcho,
    7 => Levels.ParadoxMapping,
    8 => Levels.EthicalResonance,
    9 => Levels.SelfModeling,
    10 => Levels.BeliefDecomposition,
    11 => Levels.PatternRecognition,
    12 => Levels.PhilosophicalOverride,
    13 => Levels.FormalValidation,
    :infinity => Levels.RecursiveConvergence
  }

  @level_dependencies %{
    0 => [],
    1 => [0],
    2 => [1],
    3 => [2],
    4 => [3],
    5 => [4],
    6 => [5],
    7 => [6],
    8 => [7],
    9 => [8],
    10 => [9],
    11 => [10],
    12 => [11],
    13 => [12],
    :infinity => [13]
  }

  @level_timeouts %{
    0 => 1_000,
    1 => 2_000,
    2 => 3_000,
    3 => 5_000,
    4 => 5_000,
    5 => 10_000,
    6 => 15_000,
    7 => 20_000,
    8 => 25_000,
    9 => 30_000,
    10 => 35_000,
    11 => 40_000,
    12 => 45_000,
    13 => 50_000,
    :infinity => 60_000
  }

  defstruct [:blackboard, :recursion_manager, :convergence_detector, :config]

  @type t :: %__MODULE__{
          blackboard: GenServer.server(),
          recursion_manager: RecursionManager.t(),
          convergence_detector: ConvergenceDetector.t(),
          config: map()
        }

  # Client API

  @doc """
  Starts the LevelCoordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Processes input through all nabla levels up to the specified maximum.
  """
  @spec process_pipeline(GenServer.server(), term(), keyword()) ::
          {:ok, pipeline_result()} | {:error, term()}
  def process_pipeline(server \\ __MODULE__, input, opts \\ []) do
    # Pipeline timeout: sum of all level timeouts + buffer
    # Using bounded timeout to prevent blocking forever
    timeout = Keyword.get(opts, :timeout, 300_000)
    GenServer.call(server, {:process_pipeline, input, opts}, timeout)
  end

  @doc """
  Processes a specific level with given input.
  """
  @spec process_level(GenServer.server(), level(), term(), keyword()) ::
          {:ok, processing_result()} | {:error, term()}
  def process_level(server \\ __MODULE__, level, input, opts \\ []) do
    timeout = Map.get(@level_timeouts, level, 30_000)
    GenServer.call(server, {:process_level, level, input, opts}, timeout + 5_000)
  end

  @doc """
  Returns all level modules.
  """
  @spec level_modules() :: %{level() => module()}
  def level_modules, do: @level_modules

  @doc """
  Returns dependencies for a level.
  """
  @spec level_dependencies(level()) :: [level()]
  def level_dependencies(level), do: Map.get(@level_dependencies, level, [])

  @doc """
  Gets the timeout for a specific level.
  """
  @spec level_timeout(level()) :: non_neg_integer()
  def level_timeout(level), do: Map.get(@level_timeouts, level, 30_000)

  # Server Callbacks

  @impl true
  def init(opts) do
    blackboard = Keyword.get(opts, :blackboard, Blackboard)

    state = %__MODULE__{
      blackboard: blackboard,
      recursion_manager: RecursionManager.new(Keyword.get(opts, :max_depth, 12)),
      convergence_detector: ConvergenceDetector.new(Keyword.get(opts, :convergence_config, %{})),
      config: %{
        max_level: Keyword.get(opts, :max_level, :infinity),
        parallel_enabled: Keyword.get(opts, :parallel_enabled, false),
        safety_checks: Keyword.get(opts, :safety_checks, true)
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:process_pipeline, input, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)
    max_level = Keyword.get(opts, :max_level, state.config.max_level)
    context = Keyword.get(opts, :context, %{})

    result = execute_pipeline(state, input, max_level, context)

    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    case result do
      {:ok, pipeline_result} ->
        {:reply, {:ok, %{pipeline_result | total_duration_ms: total_duration}}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:process_level, level, input, opts}, _from, state) do
    result = execute_single_level(state, level, input, opts)
    {:reply, result, state}
  end

  # Private functions

  defp execute_pipeline(state, input, max_level, context) do
    epistemic_state = EpistemicState.new()
    levels_to_process = get_levels_to_process(max_level)

    initial_acc = %{
      epistemic_state: epistemic_state,
      level_results: %{},
      previous_output: input,
      context: context,
      convergence_achieved: false,
      max_level_reached: 0
    }

    result =
      Enum.reduce_while(levels_to_process, {:ok, initial_acc}, fn level, {:ok, acc} ->
        case process_level_in_pipeline(state, level, acc) do
          {:ok, new_acc} ->
            if new_acc.convergence_achieved do
              {:halt, {:ok, new_acc}}
            else
              {:cont, {:ok, new_acc}}
            end

          {:error, reason} ->
            {:halt, {:error, {level, reason}}}
        end
      end)

    case result do
      {:ok, final_acc} ->
        {:ok,
         %{
           epistemic_state: final_acc.epistemic_state,
           level_results: final_acc.level_results,
           convergence_achieved: final_acc.convergence_achieved,
           total_duration_ms: 0,
           max_level_reached: final_acc.max_level_reached
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp process_level_in_pipeline(state, level, acc) do
    # Check safety before processing
    if state.config.safety_checks do
      case SafetyGuards.check_safety(level, acc.epistemic_state, acc.context) do
        {:ok, :safe} -> :ok
        {:error, reason} -> {:error, {:safety_violation, reason}}
      end
    end

    # Get the level module
    case get_level_module(level) do
      {:ok, module} ->
        # Prepare level input
        level_input = prepare_level_input(level, acc)

        # Execute the level
        start_time = System.monotonic_time(:millisecond)

        case execute_level_with_timeout(module, level_input, acc.context, level) do
          {:ok, output} ->
            end_time = System.monotonic_time(:millisecond)
            duration = end_time - start_time

            result = %{
              level: level,
              output: output,
              confidence: Map.get(output, :confidence, 1.0),
              duration_ms: duration,
              timestamp: DateTime.utc_now()
            }

            # Update epistemic state
            updated_epistemic =
              EpistemicState.update_level_state(
                acc.epistemic_state,
                level,
                output,
                result.confidence
              )

            # Check for convergence at infinity level
            convergence = check_convergence(state, level, output, updated_epistemic)

            # Publish to blackboard
            Blackboard.publish(state.blackboard, level, :level_output, output,
              confidence: result.confidence
            )

            new_acc = %{
              acc
              | epistemic_state: updated_epistemic,
                level_results: Map.put(acc.level_results, level, result),
                previous_output: output,
                convergence_achieved: convergence,
                max_level_reached: normalize_level(level)
            }

            {:ok, new_acc}

          {:error, reason} ->
            Logger.warning("Level #{level} failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_single_level(_state, level, input, opts) do
    case get_level_module(level) do
      {:ok, module} ->
        context = Keyword.get(opts, :context, %{})
        start_time = System.monotonic_time(:millisecond)

        case execute_level_with_timeout(module, input, context, level) do
          {:ok, output} ->
            end_time = System.monotonic_time(:millisecond)

            {:ok,
             %{
               level: level,
               output: output,
               confidence: Map.get(output, :confidence, 1.0),
               duration_ms: end_time - start_time,
               timestamp: DateTime.utc_now()
             }}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_level_with_timeout(module, input, context, level) do
    timeout = Map.get(@level_timeouts, level, 30_000)

    task =
      Task.async(fn ->
        try do
          module.process(input, context)
        rescue
          e -> {:error, {:exception, e}}
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
    end
  end

  defp get_level_module(level) do
    case Map.get(@level_modules, level) do
      nil -> {:error, {:unknown_level, level}}
      module -> {:ok, module}
    end
  end

  defp get_levels_to_process(:infinity) do
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, :infinity]
  end

  defp get_levels_to_process(max_level) when is_integer(max_level) do
    Enum.to_list(0..max_level)
  end

  defp prepare_level_input(0, acc), do: acc.previous_output

  defp prepare_level_input(level, acc) do
    deps = Map.get(@level_dependencies, level, [])

    dep_outputs =
      Map.new(deps, fn dep_level ->
        case Map.get(acc.level_results, dep_level) do
          %{output: output} -> {dep_level, output}
          nil -> {dep_level, nil}
        end
      end)

    %{
      previous_output: acc.previous_output,
      dependency_outputs: dep_outputs,
      epistemic_state: acc.epistemic_state
    }
  end

  defp check_convergence(_state, :infinity, output, _epistemic_state) do
    Map.get(output, :converged, false)
  end

  defp check_convergence(_state, _level, _output, _epistemic_state), do: false

  defp normalize_level(:infinity), do: 14
  defp normalize_level(level), do: level
end
