defmodule PrismaticAiAlignmentCore.Behaviors.ValueAssessor do
  @moduledoc """
  GenServer behavior template for value assessment engines.

  Provides a standardized GenServer structure for modules that
  perform value system assessment operations. Includes default
  state management, value assessment dispatch, and value system
  update handling.

  ## Usage

      defmodule MyValueAssessor do
        use PrismaticAiAlignmentCore.Behaviors.ValueAssessor

        @impl true
        def init_assessor(opts) do
          {:ok, %{value_system: opts[:value_system] || %{}}}
        end

        @impl true
        def handle_value_assessment(subject, opts, state) do
          scores = compute_scores(subject, state.value_system)
          {:reply, {:ok, scores}, state}
        end
      end

  ## Callbacks

  - `init_assessor/1` - Initialize assessor state from options (required)
  - `handle_value_assessment/3` - Handle value assessment requests (required)
  - `handle_value_system_update/2` - Handle value system updates (optional)

  ## Injected GenServer Plumbing

  The `__using__/1` macro injects:

  - `start_link/1` with optional `:name` key (defaults to `__MODULE__`)
  - `GenServer.init/1` delegating to `init_assessor/1`
  - `handle_call` clauses for `{:assess_values, subject, opts}` and
    `{:update_system, value_system}`
  - Public API functions `assess_values/3` and `update_system/2`

  ## Examples

      # Start the assessor
      {:ok, pid} = MyValueAssessor.start_link(value_system: healthcare_values())

      # Assess values
      {:ok, scores} = MyValueAssessor.assess_values(pid, decision, [])

      # Update the value system (if handle_value_system_update/2 is implemented)
      :ok = MyValueAssessor.update_system(pid, new_value_system)

  """

  @doc """
  Initialize the value assessor state.

  Called during `GenServer.init/1`. Returns `{:ok, state}` to proceed
  or `{:error, reason}` to stop the process.
  """
  @callback init_assessor(opts :: keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Handle a value assessment request.

  Receives the subject to assess, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_value_assessment(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc """
  Handle a value system update.

  Receives the new value system and current state. Must return a
  standard `GenServer.handle_call/3` reply tuple. This callback is
  optional; if not implemented, update calls return
  `{:error, {:optional_callback, callback_name, module}}`.
  """
  @callback handle_value_system_update(value_system :: term(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @optional_callbacks handle_value_system_update: 2

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      @behaviour PrismaticAiAlignmentCore.Behaviors.ValueAssessor

      @doc """
      Starts the value assessor as a linked GenServer process.

      ## Options

      - `:name` - Process registration name (defaults to `__MODULE__`)

      All options are forwarded to `init_assessor/1`.
      """
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(init_opts \\ []) do
        name = Keyword.get(init_opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, init_opts, name: name)
      end

      @impl GenServer
      def init(opts) do
        case init_assessor(opts) do
          {:ok, state} -> {:ok, state}
          {:error, reason} -> {:stop, reason}
        end
      end

      @impl GenServer
      def handle_call({:assess_values, subject, opts}, _from, state) do
        handle_value_assessment(subject, opts, state)
      end

      def handle_call({:update_system, value_system}, _from, state) do
        if function_exported?(__MODULE__, :handle_value_system_update, 2) do
          handle_value_system_update(value_system, state)
        else
          # NMND DOCTRINE: Descriptive response for optional callback
          {:reply, {:error, {:optional_callback, :handle_value_system_update, __MODULE__}}, state}
        end
      end

      @doc """
      Assess a subject against the configured value system.

      Sends a synchronous `{:assess_values, subject, opts}` call to the assessor.
      """
      @spec assess_values(GenServer.server(), term(), keyword()) :: term()
      def assess_values(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:assess_values, subject, opts}, 5_000)
      end

      @doc """
      Update the value system used for assessments.

      Sends a synchronous `{:update_system, value_system}` call to the assessor.
      Returns `{:error, {:optional_callback, :handle_value_system_update, module}}`
      if `handle_value_system_update/2` is not defined.
      """
      @spec update_system(GenServer.server(), term()) :: term()
      def update_system(server \\ __MODULE__, value_system) do
        GenServer.call(server, {:update_system, value_system}, 5_000)
      end

      defoverridable start_link: 0, start_link: 1
    end
  end
end
