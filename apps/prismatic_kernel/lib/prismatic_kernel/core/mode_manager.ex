defmodule PrismaticKernel.Core.ModeManager do
  @moduledoc """
  Mode Manager for the Prismatic Self-Healing Kernel.

  This GenServer manages operational modes and handles mode transitions with
  validation. It enforces mode-specific behavior and constraints, providing
  configuration and status APIs for the kernel system.

  ## Operational Modes

  - **AUTO**: Automatically detect and fix issues without human intervention
    - Highest automation level
    - Immediate fix application after analysis
    - Automatic rollback on failure
    - Suitable for well-tested, low-risk environments

  - **ASSIST**: Generate fixes but require human approval before application
    - Balanced automation with human oversight
    - Fix generation is automatic
    - Human approval required before application
    - Suitable for production environments with change control

  - **DRIVE**: User-guided fix selection and application
    - Lowest automation level
    - Human input required for fix selection
    - Multiple options presented to user
    - Suitable for complex issues requiring human judgment

  ## Mode Transitions

  Mode transitions are validated and logged. Invalid transitions are rejected
  with appropriate error messages. The system maintains mode history and
  provides rollback capabilities.

  ## Configuration

      config :prismatic_kernel, PrismaticKernel.Core.ModeManager,
        default_mode: :assist,
        mode_transition_timeout: 5_000,
        require_approval_for_auto: true

  """

  use GenServer
  require Logger

  @type mode :: :auto | :assist | :drive
  @type mode_config :: %{
    automation_level: :high | :medium | :low,
    requires_approval: boolean(),
    allows_rollback: boolean(),
    max_concurrent_operations: pos_integer(),
    timeout_ms: pos_integer()
  }

  @type mode_transition :: %{
    from: mode(),
    to: mode(),
    timestamp: DateTime.t(),
    reason: String.t(),
    approved_by: String.t() | nil
  }

  defstruct [
    :current_mode,
    :mode_history,
    :mode_configs,
    :transition_locks,
    :pending_transitions
  ]

  @type t :: %__MODULE__{
    current_mode: mode(),
    mode_history: [mode_transition()],
    mode_configs: %{mode() => mode_config()},
    transition_locks: MapSet.t(),
    pending_transitions: map()
  }

  @valid_modes [:auto, :assist, :drive]
  @valid_transitions %{
    auto: [:assist, :drive],
    assist: [:auto, :drive],
    drive: [:auto, :assist]
  }

  ## Public API

  @doc """
  Starts the Mode Manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current operational mode.
  """
  @spec get_current_mode() :: mode()
  def get_current_mode do
    GenServer.call(__MODULE__, :get_current_mode, 30_000)
  end

  @doc """
  Gets the current operational mode from a specific pid.
  """
  @spec get_current_mode(pid()) :: mode()
  def get_current_mode(pid) do
    GenServer.call(pid, :get_current_mode, 30_000)
  end

  @doc """
  Sets the operational mode with optional approval.
  """
  @spec set_mode(mode(), keyword()) :: :ok | {:error, term()}
  def set_mode(new_mode, opts \\ []) do
    GenServer.call(__MODULE__, {:set_mode, new_mode, opts}, 30_000)
  end

  @doc """
  Gets the configuration for a specific mode.
  """
  @spec get_mode_config(mode()) :: {:ok, mode_config()} | {:error, :invalid_mode}
  def get_mode_config(mode) do
    GenServer.call(__MODULE__, {:get_mode_config, mode}, 30_000)
  end

  @doc """
  Gets the mode transition history.
  """
  @spec get_mode_history(pos_integer()) :: [mode_transition()]
  def get_mode_history(limit \\ 20) do
    GenServer.call(__MODULE__, {:get_mode_history, limit}, 30_000)
  end

  @doc """
  Validates if a mode transition is allowed.
  """
  @spec validate_transition(mode(), mode()) :: :ok | {:error, term()}
  def validate_transition(from_mode, to_mode) do
    GenServer.call(__MODULE__, {:validate_transition, from_mode, to_mode}, 30_000)
  end

  @doc """
  Gets all valid modes.
  """
  @spec get_valid_modes() :: [mode()]
  def get_valid_modes, do: @valid_modes

  @doc """
  Checks if the current mode allows automatic operations.
  """
  @spec allows_automatic_operations?() :: boolean()
  def allows_automatic_operations? do
    GenServer.call(__MODULE__, :allows_automatic_operations, 30_000)
  end

  @doc """
  Checks if the current mode requires approval for operations.
  """
  @spec requires_approval?() :: boolean()
  def requires_approval? do
    GenServer.call(__MODULE__, :requires_approval, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting PrismaticKernel Mode Manager")

    default_mode = Keyword.get(opts, :default_mode, default_mode())

    unless default_mode in @valid_modes do
      raise ArgumentError, "Invalid default mode: #{default_mode}. Must be one of #{inspect(@valid_modes)}"
    end

    state = %__MODULE__{
      current_mode: default_mode,
      mode_history: [],
      mode_configs: load_mode_configs(),
      transition_locks: MapSet.new(),
      pending_transitions: %{}
    }

    # Log initial mode
    initial_transition = %{
      from: nil,
      to: default_mode,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      reason: "Initial mode setting",
      approved_by: "system"
    }

    new_state = %{state | mode_history: [initial_transition]}

    Logger.info("Mode Manager started in #{default_mode} mode")
    {:ok, new_state}
  end

  @impl true
  def handle_call(:get_current_mode, _from, state) do
    {:reply, state.current_mode, state}
  end

  @impl true
  def handle_call({:set_mode, new_mode, opts}, _from, state) do
    case perform_mode_transition(state.current_mode, new_mode, opts, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_mode_config, mode}, _from, state) do
    case Map.get(state.mode_configs, mode) do
      nil -> {:reply, {:error, :invalid_mode}, state}
      config -> {:reply, {:ok, config}, state}
    end
  end

  @impl true
  def handle_call({:get_mode_history, limit}, _from, state) do
    history = Enum.take(state.mode_history, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_call({:validate_transition, from_mode, to_mode}, _from, state) do
    result = validate_mode_transition(from_mode, to_mode)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:allows_automatic_operations, _from, state) do
    config = Map.get(state.mode_configs, state.current_mode)
    allows = config.automation_level == :high
    {:reply, allows, state}
  end

  @impl true
  def handle_call(:requires_approval, _from, state) do
    config = Map.get(state.mode_configs, state.current_mode)
    {:reply, config.requires_approval, state}
  end

  ## Private Functions

  defp perform_mode_transition(current_mode, new_mode, opts, state) do
    reason = Keyword.get(opts, :reason, "Manual mode change")
    approved_by = Keyword.get(opts, :approved_by, "system")

    cond do
      current_mode == new_mode ->
        {:error, :same_mode}

      new_mode not in @valid_modes ->
        {:error, {:invalid_mode, new_mode}}

      not valid_transition?(current_mode, new_mode) ->
        {:error, {:invalid_transition, current_mode, new_mode}}

      MapSet.member?(state.transition_locks, current_mode) ->
        {:error, :mode_locked}

      requires_approval_for_transition?(current_mode, new_mode) and not approved?(opts) ->
        {:error, :approval_required}

      true ->
        execute_mode_transition(current_mode, new_mode, reason, approved_by, state)
    end
  end

  defp execute_mode_transition(from_mode, to_mode, reason, approved_by, state) do
    Logger.info("Transitioning from #{from_mode} to #{to_mode} mode: #{reason}")

    transition = %{
      from: from_mode,
      to: to_mode,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      reason: reason,
      approved_by: approved_by
    }

    new_history = [transition | Enum.take(state.mode_history, 49)]
    new_state = %{state |
      current_mode: to_mode,
      mode_history: new_history
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_kernel, :mode, :changed],
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)},
      %{
        from_mode: from_mode,
        to_mode: to_mode,
        reason: reason,
        approved_by: approved_by
      }
    )

    # Broadcast mode change
    Phoenix.PubSub.broadcast(
      PrismaticKernel.PubSub,
      "kernel:mode",
      {:mode_changed, from_mode, to_mode, transition}
    )

    {:ok, new_state}
  end

  defp validate_mode_transition(from_mode, to_mode) do
    cond do
      from_mode not in @valid_modes ->
        {:error, {:invalid_mode, from_mode}}

      to_mode not in @valid_modes ->
        {:error, {:invalid_mode, to_mode}}

      from_mode == to_mode ->
        {:error, :same_mode}

      not valid_transition?(from_mode, to_mode) ->
        {:error, {:invalid_transition, from_mode, to_mode}}

      true ->
        :ok
    end
  end

  defp valid_transition?(from_mode, to_mode) do
    allowed_transitions = Map.get(@valid_transitions, from_mode, [])
    to_mode in allowed_transitions
  end

  defp requires_approval_for_transition?(from_mode, to_mode) do
    # AUTO mode transitions require approval by default
    case {from_mode, to_mode} do
      {_, :auto} -> require_approval_for_auto?()
      {:auto, _} -> require_approval_for_auto?()
      _ -> false
    end
  end

  defp approved?(opts) do
    Keyword.has_key?(opts, :approved_by) and
    Keyword.get(opts, :approved_by) != nil
  end

  defp load_mode_configs do
    %{
      auto: %{
        automation_level: :high,
        requires_approval: false,
        allows_rollback: true,
        max_concurrent_operations: 5,
        timeout_ms: 300_000  # 5 minutes
      },
      assist: %{
        automation_level: :medium,
        requires_approval: true,
        allows_rollback: true,
        max_concurrent_operations: 3,
        timeout_ms: 600_000  # 10 minutes
      },
      drive: %{
        automation_level: :low,
        requires_approval: true,
        allows_rollback: true,
        max_concurrent_operations: 1,
        timeout_ms: 1_800_000  # 30 minutes
      }
    }
  end

  defp default_mode do
    Application.get_env(:prismatic_kernel, :default_mode, :assist)
  end

  defp require_approval_for_auto? do
    Application.get_env(:prismatic_kernel, :require_approval_for_auto, true)
  end
end
