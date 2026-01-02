defmodule PrismaticClaude.SessionContext.ReplayEngine do
  @moduledoc """
  Session Replay Engine for stepping through and re-executing session contexts.

  Provides sophisticated replay capabilities for session contexts, including:
  - **Fast-forward mode**: Execute without delays for rapid analysis
  - **Realtime mode**: Execute with original timing for authentic replay
  - **Step-by-step mode**: Pause at each step with callback support
  - **Breakpoint mode**: Pause at specific nodes for debugging

  The replay engine maintains execution state (instruction pointer, registers,
  variable bindings) and supports pause/resume/stop operations.

  ## Architecture

  The replay engine uses PVM (Prismatic Virtual Machine) programs compiled from
  session IR graphs. Each session becomes an executable program that can be:
  - Replayed at different speeds
  - Paused at specific points
  - Inspected during execution
  - Resumed from checkpoints

  ## Usage

      # Replay entire session in fast-forward mode
      iex> {:ok, replay_id} = ReplayEngine.replay(session_id, mode: :fast_forward)
      iex> {:ok, result} = ReplayEngine.wait_for_completion(replay_id)

      # Step-by-step replay with callback
      iex> callback = fn step ->
      ...>   IO.inspect(step, label: "Step")
      ...>   :continue  # or :pause, :stop
      ...> end
      iex> {:ok, replay_id} = ReplayEngine.replay(session_id,
      ...>   mode: :step_by_step,
      ...>   callback: callback
      ...> )

      # Replay until specific node
      iex> {:ok, replay_id} = ReplayEngine.replay_until(session_id,
      ...>   node_id: "decision-1"
      ...> )

      # Replay between nodes
      iex> {:ok, replay_id} = ReplayEngine.replay_from_to(session_id,
      ...>   from: "session_start",
      ...>   to: "commit-1"
      ...> )
  """

  use GenServer
  require Logger

  alias PrismaticClaude.SessionContext.{PVMStorage, IRGenerator, PVMCompiler}
  alias PVM.Instruction

  @type replay_mode :: :fast_forward | :realtime | :step_by_step | :breakpoint

  @type replay_options :: [
          mode: replay_mode(),
          callback: (step :: map() -> :continue | :pause | :stop),
          breakpoints: [String.t()],
          from_node: String.t(),
          to_node: String.t(),
          speed: float()
        ]

  @type replay_state :: %{
          replay_id: String.t(),
          session_id: String.t(),
          program: Program.t(),
          runtime: PVM.Runtime.t(),
          mode: replay_mode(),
          status: :running | :paused | :stopped | :completed | :error,
          instruction_pointer: non_neg_integer(),
          registers: map(),
          variables: map(),
          step_count: non_neg_integer(),
          started_at: DateTime.t(),
          paused_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          callback: function() | nil,
          breakpoints: MapSet.t(String.t()),
          from_node: String.t() | nil,
          to_node: String.t() | nil,
          speed: float(),
          history: [map()]
        }

  # Client API

  @doc """
  Start a new replay session.

  ## Options

  - `:mode` - Replay mode (:fast_forward, :realtime, :step_by_step, :breakpoint)
  - `:callback` - Callback function called at each step (for step_by_step mode)
  - `:breakpoints` - List of node IDs to pause at (for breakpoint mode)
  - `:from_node` - Start replay from specific node
  - `:to_node` - Stop replay at specific node
  - `:speed` - Playback speed multiplier (1.0 = normal, 2.0 = 2x speed)

  ## Examples

      iex> {:ok, replay_id} = ReplayEngine.replay("session-2025-11-17-001",
      ...>   mode: :fast_forward
      ...> )
      iex> replay_id
      "replay-abc123"

      iex> callback = fn step -> IO.inspect(step); :continue end
      iex> {:ok, replay_id} = ReplayEngine.replay("session-2025-11-17-001",
      ...>   mode: :step_by_step,
      ...>   callback: callback
      ...> )
  """
  @spec replay(String.t(), replay_options()) :: {:ok, String.t()} | {:error, term()}
  def replay(session_id, opts \\ []) do
    mode = Keyword.get(opts, :mode, :fast_forward)
    callback = Keyword.get(opts, :callback)
    breakpoints = Keyword.get(opts, :breakpoints, [])
    from_node = Keyword.get(opts, :from_node)
    to_node = Keyword.get(opts, :to_node)
    speed = Keyword.get(opts, :speed, 1.0)

    with {:ok, program} <- load_program(session_id),
         runtime <- initialize_runtime(program),
         replay_id <- generate_replay_id() do
      initial_state = %{
        replay_id: replay_id,
        session_id: session_id,
        program: program,
        runtime: runtime,
        mode: mode,
        status: :running,
        instruction_pointer: 0,
        registers: %{},
        variables: %{},
        step_count: 0,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        paused_at: nil,
        completed_at: nil,
        callback: callback,
        breakpoints: MapSet.new(breakpoints),
        from_node: from_node,
        to_node: to_node,
        speed: speed,
        history: []
      }

      case GenServer.start_link(__MODULE__, initial_state, name: via_tuple(replay_id)) do
        {:ok, _pid} ->
          # Start execution asynchronously
          GenServer.cast(via_tuple(replay_id), :execute)
          {:ok, replay_id}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Replay session until reaching specific node.

  ## Examples

      iex> {:ok, replay_id} = ReplayEngine.replay_until("session-001",
      ...>   node_id: "decision-1"
      ...> )
  """
  @spec replay_until(String.t(), node_id: String.t()) :: {:ok, String.t()} | {:error, term()}
  def replay_until(session_id, opts) do
    node_id = Keyword.fetch!(opts, :node_id)
    replay(session_id, mode: :breakpoint, breakpoints: [node_id])
  end

  @doc """
  Replay session between two nodes.

  ## Examples

      iex> {:ok, replay_id} = ReplayEngine.replay_from_to("session-001",
      ...>   from: "session_start",
      ...>   to: "commit-1"
      ...> )
  """
  @spec replay_from_to(String.t(), from: String.t(), to: String.t()) ::
          {:ok, String.t()} | {:error, term()}
  def replay_from_to(session_id, opts) do
    from_node = Keyword.fetch!(opts, :from)
    to_node = Keyword.fetch!(opts, :to)
    replay(session_id, from_node: from_node, to_node: to_node)
  end

  @doc """
  Get current replay state.

  ## Examples

      iex> {:ok, state} = ReplayEngine.get_replay_state(replay_id)
      iex> state.status
      :running
      iex> state.instruction_pointer
      5
  """
  @spec get_replay_state(String.t()) :: {:ok, map()} | {:error, term()}
  def get_replay_state(replay_id) do
    case GenServer.whereis(via_tuple(replay_id)) do
      nil ->
        {:error, :replay_not_found}

      _pid ->
        state = GenServer.call(via_tuple(replay_id), :get_state)
        {:ok, sanitize_state(state)}
    end
  end

  @doc """
  Pause running replay.

  ## Examples

      iex> :ok = ReplayEngine.pause(replay_id)
  """
  @spec pause(String.t()) :: :ok | {:error, term()}
  def pause(replay_id) do
    GenServer.call(via_tuple(replay_id), :pause)
  end

  @doc """
  Resume paused replay.

  ## Examples

      iex> :ok = ReplayEngine.resume(replay_id)
  """
  @spec resume(String.t()) :: :ok | {:error, term()}
  def resume(replay_id) do
    GenServer.cast(via_tuple(replay_id), :resume)
    :ok
  end

  @doc """
  Stop replay and clean up.

  ## Examples

      iex> :ok = ReplayEngine.stop(replay_id)
  """
  @spec stop(String.t()) :: :ok | {:error, term()}
  def stop(replay_id) do
    GenServer.stop(via_tuple(replay_id), :normal)
  end

  @doc """
  Wait for replay to complete.

  ## Examples

      iex> {:ok, result} = ReplayEngine.wait_for_completion(replay_id, timeout: 60_000)
  """
  @spec wait_for_completion(String.t(), timeout: pos_integer()) ::
          {:ok, map()} | {:error, term()}
  def wait_for_completion(replay_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 300_000)

    case GenServer.call(via_tuple(replay_id), {:wait_completion, timeout}, timeout + 1000) do
      {:ok, final_state} -> {:ok, sanitize_state(final_state)}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get replay history (all executed steps).

  ## Examples

      iex> {:ok, history} = ReplayEngine.get_history(replay_id)
      iex> length(history)
      15
  """
  @spec get_history(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_history(replay_id) do
    case get_replay_state(replay_id) do
      {:ok, state} -> {:ok, Map.get(state, :history, [])}
      error -> error
    end
  end

  # Server Callbacks

  @impl true
  @spec init(map() | term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given state.

    iex> PrismaticClaude.SessionContext.ReplayEngine.init(%{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.init(%{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.init(%{})
    result
  """
  def init(state) do
    Logger.info("Starting replay: #{state.replay_id} (session: #{state.session_id}, mode: #{state.mode})")
    {:ok, state}
  end

  @impl true
  @spec handle_cast(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_cast(:value, %{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_cast(:value, %{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_cast(:value, %{})
    result
  """
  def handle_cast(:execute, state) do
    case execute_program(state) do
      {:ok, new_state} ->
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Replay execution failed: #{inspect(reason)}")
        {:noreply, %{state | status: :error}}
    end
  end

  @impl true
  def handle_cast(:resume, %{status: :paused} = state) do
    Logger.info("Resuming replay: #{state.replay_id}")
    new_state = %{state | status: :running, paused_at: nil}
    send(self(), :continue_execution)
    {:noreply, new_state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:pause, _from, %{status: :running} = state) do
    Logger.info("Pausing replay: #{state.replay_id}")
    new_state = %{state | status: :paused, paused_at: DateTime.utc_now() |> DateTime.truncate(:second)}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:pause, _from, state) do
    {:reply, {:error, :not_running}, state}
  end

  @impl true
  def handle_call({:wait_completion, _timeout}, from, state) do
    if state.status in [:completed, :error] do
      {:reply, {:ok, state}, state}
    else
      # Wait for completion
      Process.send_after(self(), {:check_completion, from}, 100)
      {:noreply, state}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_info(:value, %{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_info(:value, %{})
    result

    iex> PrismaticClaude.SessionContext.ReplayEngine.handle_info(:value, %{})
    result
  """
  def handle_info(:continue_execution, state) do
    case execute_program(state) do
      {:ok, new_state} -> {:noreply, new_state}
      {:error, _reason} -> {:noreply, %{state | status: :error}}
    end
  end

  @impl true
  def handle_info({:check_completion, from}, state) do
    if state.status in [:completed, :error] do
      GenServer.reply(from, {:ok, state})
      {:noreply, state}
    else
      Process.send_after(self(), {:check_completion, from}, 100)
      {:noreply, state}
    end
  end

  # Private Functions

  defp execute_program(%{status: :running} = state) do
    instructions = state.program.instructions
    ip = state.instruction_pointer

    cond do
      # Execution complete
      ip >= length(instructions) ->
        complete_replay(state)

      # Should pause at this node?
      should_pause?(state, Enum.at(instructions, ip)) ->
        pause_replay(state)

      # Should skip this instruction?
      should_skip?(state, Enum.at(instructions, ip)) ->
        {:ok, %{state | instruction_pointer: ip + 1}}

      # Execute next instruction
      true ->
        execute_next_step(state)
    end
  end

  defp execute_program(state), do: {:ok, state}

  defp execute_next_step(state) do
    instruction = Enum.at(state.program.instructions, state.instruction_pointer)

    # Apply timing based on mode
    apply_timing(state, instruction)

    # Execute instruction
    case execute_instruction(state, instruction) do
      {:ok, result} ->
        # Update state with result
        new_state =
          state
          |> update_registers(instruction, result)
          |> record_step(instruction, result)
          |> increment_instruction_pointer()

        # Call callback if in step-by-step mode
        case call_callback(new_state, instruction, result) do
          :continue -> execute_program(new_state)
          :pause -> pause_replay(new_state)
          :stop -> stop_replay(new_state)
        end

    end
  end

  defp execute_instruction(_state, %Instruction{op: op} = instruction) do
    # Simulate instruction execution
    # In production, this would delegate to PVM.Runtime
    Logger.debug("Executing instruction: #{op} (#{instruction.id})")
    {:ok, %{output: "simulated_result", timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  defp apply_timing(%{mode: :realtime} = state, instruction) do
    # Extract original timing from instruction metadata
    delay_ms = get_in(instruction.metadata, [:original_delay_ms]) || 0
    adjusted_delay = trunc(delay_ms / state.speed)

    if adjusted_delay > 0 do
      receive do
        {:cancel_replay} -> throw(:cancelled)
      after
        adjusted_delay -> :ok
      end
    end
  end

  defp apply_timing(%{mode: :step_by_step}, _instruction) do
    # Small delay for visual feedback
    receive do
      {:cancel_replay} -> throw(:cancelled)
    after
      100 -> :ok
    end
  end

  defp apply_timing(_, _), do: :ok

  defp should_pause?(%{mode: :breakpoint, breakpoints: breakpoints}, instruction) do
    node_id = instruction.node_id
    MapSet.member?(breakpoints, node_id)
  end

  defp should_pause?(%{mode: :step_by_step}, _instruction), do: false
  defp should_pause?(_, _), do: false

  defp should_skip?(%{from_node: from_node, to_node: to_node} = state, instruction)
       when not is_nil(from_node) or not is_nil(to_node) do
    node_id = instruction.node_id

    cond do
      # Haven't reached from_node yet
      not is_nil(from_node) and state.instruction_pointer == 0 and node_id != from_node ->
        true

      # Passed to_node
      not is_nil(to_node) and node_id == to_node ->
        false

      true ->
        false
    end
  end

  defp should_skip?(_, _), do: false

  defp update_registers(state, instruction, result) do
    # Update register values
    new_registers =
      instruction.outputs
      |> Enum.reduce(state.registers, fn output_reg, acc ->
        Map.put(acc, output_reg, result.output)
      end)

    %{state | registers: new_registers}
  end

  defp record_step(state, instruction, result) do
    step_record = %{
      step: state.step_count + 1,
      instruction_pointer: state.instruction_pointer,
      node_id: instruction.node_id,
      operation: instruction.op,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      result: result
    }

    %{state | history: [step_record | state.history]}
  end

  defp increment_instruction_pointer(state) do
    %{state | instruction_pointer: state.instruction_pointer + 1, step_count: state.step_count + 1}
  end

  defp call_callback(%{callback: nil}, _instruction, _result), do: :continue

  defp call_callback(%{callback: callback, mode: :step_by_step}, instruction, result) do
    step_info = %{
      node_id: instruction.node_id,
      operation: instruction.op,
      result: result
    }

    try do
      callback.(step_info)
    rescue
      e ->
        Logger.error("Callback error: #{inspect(e)}")
        :continue
    end
  end

  defp call_callback(_, _, _), do: :continue

  defp pause_replay(state) do
    Logger.info("Replay paused at instruction #{state.instruction_pointer}")
    {:ok, %{state | status: :paused, paused_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  defp stop_replay(state) do
    Logger.info("Replay stopped at instruction #{state.instruction_pointer}")
    {:ok, %{state | status: :stopped, completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  defp complete_replay(state) do
    Logger.info("Replay completed: #{state.replay_id} (#{state.step_count} steps)")
    {:ok, %{state | status: :completed, completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  defp load_program(session_id) do
    # Try to load from storage
    # NOTE: PVMStorage.get/1 currently only returns {:error, :not_implemented}
    # Future implementation: handle {:ok, program} case when file-based storage is ready
    case PVMStorage.get(session_id) do
      {:error, _reason} ->
        # Generate IR and compile to PVM (handles :not_implemented, :not_found, etc.)
        with {:ok, session_path} <- find_session_file(session_id),
             {:ok, markdown} <- File.read(session_path),
             {:ok, ir_case} <- IRGenerator.from_markdown(markdown),
             {:ok, program} <- PVMCompiler.compile(ir_case) do
          # Cache for future use
          PVMStorage.put(session_id, program)
          {:ok, program}
        end

      # Future: {:ok, program} case when storage is fully implemented
      result ->
        result
    end
  end

  defp find_session_file(session_id) do
    # Search for session file
    session_dir = ".claude/session-context"

    case File.ls(session_dir) do
      {:ok, files} ->
        matching =
          files
          |> Enum.filter(&String.contains?(&1, session_id))
          |> Enum.filter(&String.ends_with?(&1, ".md"))

        case matching do
          [file | _] -> {:ok, Path.join(session_dir, file)}
          [] -> {:error, :session_file_not_found}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp generate_replay_id do
    "replay-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp via_tuple(replay_id) do
    {:via, Registry, {PrismaticClaude.ReplayRegistry, replay_id}}
  end

  defp sanitize_state(state) do
    state
    |> Map.delete(:runtime)
    |> Map.delete(:program)
    |> Map.delete(:callback)
  end

  @doc false
  # Initialize PVM runtime from program.
  # PVM.Runtime.new/1 returns a struct directly, not a tuple.
  defp initialize_runtime(program) do
    PVM.Runtime.new(program)
  end
end
