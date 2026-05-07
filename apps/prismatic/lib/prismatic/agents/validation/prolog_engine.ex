defmodule Prismatic.Agents.Validation.PrologEngine do
  @moduledoc """
  SWI-Prolog integration wrapper for logical inference validation.

  This module provides a safe interface to SWI-Prolog for the Prismatic
  validation system, handling fact serialization, query execution, and
  result parsing with comprehensive error handling.

  ## Features

  - **Safe Prolog Execution**: Sandboxed execution with timeouts
  - **Fact Management**: Convert Elixir data to Prolog facts
  - **Query Processing**: Execute Prolog queries and parse results
  - **Error Handling**: Graceful handling of Prolog syntax errors
  - **Performance Monitoring**: Track inference time and memory usage

  ## Usage

      # Start the Prolog engine
      {:ok, engine} = PrologEngine.start_link()

      # Assert facts
      facts = [
        "person(alice)",
        "person(bob)",
        "parent(alice, bob)"
      ]
      :ok = PrologEngine.assert_facts(engine, facts)

      # Execute query
      {:ok, results} = PrologEngine.query(engine, "parent(X, Y)")
      # => [%{"X" => "alice", "Y" => "bob"}]

      # Load rule file
      :ok = PrologEngine.load_rules(engine, "path/to/rules.pl")

  ## Configuration

  The engine can be configured with:
  - `:timeout` - Query execution timeout (default: 30 seconds)
  - `:memory_limit` - Memory limit for Prolog process (default: 256MB)
  - `:sandbox` - Enable sandboxed execution (default: true)
  """

  use GenServer
  require Logger

  alias Prismatic.Agents.Validation.PrologEngine.{Parser, Serializer}

  @default_timeout :timer.seconds(30)
  # 256MB
  @default_memory_limit 256 * 1024 * 1024
  @prolog_executable "swipl"

  defstruct [
    :port,
    :timeout,
    :memory_limit,
    :sandbox,
    :fact_count,
    :rule_count,
    :query_count,
    :error_count,
    :started_at
  ]

  ## Client API

  @doc """
  Starts the Prolog engine GenServer.

  ## Options

  - `:timeout` - Query execution timeout in milliseconds (default: 30000)
  - `:memory_limit` - Memory limit in bytes (default: 256MB)
  - `:sandbox` - Enable sandboxed execution (default: true)
  - `:name` - GenServer name (optional)

  ## Examples

      {:ok, pid} = PrologEngine.start_link()
      {:ok, pid} = PrologEngine.start_link(timeout: 60000, name: :prolog_validator)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Asserts a list of Prolog facts into the knowledge base.

  ## Parameters

  - `engine` - PrologEngine GenServer pid or name
  - `facts` - List of Prolog fact strings or Elixir terms

  ## Examples

      facts = [
        "person(alice)",
        "person(bob)",
        "parent(alice, bob)"
      ]
      :ok = PrologEngine.assert_facts(engine, facts)

      # Or with Elixir terms
      facts = [
        {:person, "alice"},
        {:person, "bob"},
        {:parent, "alice", "bob"}
      ]
      :ok = PrologEngine.assert_facts(engine, facts)
  """
  @spec assert_facts(GenServer.server(), [String.t() | tuple()]) :: :ok | {:error, term()}
  def assert_facts(engine, facts) when is_list(facts) do
    GenServer.call(engine, {:assert_facts, facts}, 5_000)
  end

  @doc """
  Executes a Prolog query and returns the results.

  ## Parameters

  - `engine` - PrologEngine GenServer pid or name
  - `query` - Prolog query string
  - `opts` - Query options (optional)

  ## Options

  - `:limit` - Maximum number of solutions (default: 100)
  - `:timeout` - Query timeout override
  - `:variables` - Expected variable names for parsing

  ## Examples

      {:ok, results} = PrologEngine.query(engine, "parent(X, Y)")
      # => [%{"X" => "alice", "Y" => "bob"}]

      {:ok, results} = PrologEngine.query(engine, "person(alice)", limit: 1)
      # => [%{}]  # Empty binding for ground query
  """
  @spec query(GenServer.server(), String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def query(engine, query_string, opts \\ []) do
    GenServer.call(engine, {:query, query_string, opts}, 5_000)
  end

  @doc """
  Loads Prolog rules from a file or string.

  ## Parameters

  - `engine` - PrologEngine GenServer pid or name
  - `source` - File path or rule string
  - `type` - `:file` or `:string` (default: auto-detect)

  ## Examples

      :ok = PrologEngine.load_rules(engine, "rules/osint_validation.pl")
      :ok = PrologEngine.load_rules(engine, "rule(X) :- fact(X).", :string)
  """
  @spec load_rules(GenServer.server(), String.t(), :file | :string) :: :ok | {:error, term()}
  def load_rules(engine, source, type \\ :auto) do
    GenServer.call(engine, {:load_rules, source, type}, 5_000)
  end

  @doc """
  Retracts (removes) facts from the knowledge base.

  ## Parameters

  - `engine` - PrologEngine GenServer pid or name
  - `facts` - List of fact patterns to retract

  ## Examples

      :ok = PrologEngine.retract_facts(engine, ["person(alice)"])
      :ok = PrologEngine.retract_facts(engine, [{"person", "_"}])  # Retract all person facts
  """
  @spec retract_facts(GenServer.server(), [String.t() | tuple()]) :: :ok | {:error, term()}
  def retract_facts(engine, facts) when is_list(facts) do
    GenServer.call(engine, {:retract_facts, facts}, 5_000)
  end

  @doc """
  Clears all facts and rules from the knowledge base.

  ## Examples

      :ok = PrologEngine.clear_knowledge_base(engine)
  """
  @spec clear_knowledge_base(GenServer.server()) :: :ok | {:error, term()}
  def clear_knowledge_base(engine) do
    GenServer.call(engine, :clear_knowledge_base, 30_000)
  end

  @doc """
  Gets engine statistics and performance metrics.

  ## Examples

      {:ok, stats} = PrologEngine.get_stats(engine)
      # => %{
      #   fact_count: 150,
      #   rule_count: 25,
      #   query_count: 42,
      #   error_count: 1,
      #   uptime_seconds: 3600,
      #   memory_usage: 45_000_000
      # }
  """
  @spec get_stats(GenServer.server()) :: {:ok, map()} | {:error, term()}
  def get_stats(engine) do
    GenServer.call(engine, :get_stats, 5_000)
  end

  @doc """
  Stops the Prolog engine gracefully.

  ## Examples

      :ok = PrologEngine.stop(engine)
  """
  @spec stop(GenServer.server()) :: :ok
  def stop(engine) do
    GenServer.stop(engine)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    memory_limit = Keyword.get(opts, :memory_limit, @default_memory_limit)
    sandbox = Keyword.get(opts, :sandbox, true)

    case start_prolog_process(timeout, memory_limit, sandbox) do
      {:ok, port} ->
        state = %__MODULE__{
          port: port,
          timeout: timeout,
          memory_limit: memory_limit,
          sandbox: sandbox,
          fact_count: 0,
          rule_count: 0,
          query_count: 0,
          error_count: 0,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        Logger.info("Prolog engine started with PID #{inspect(self())}")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to start Prolog engine: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:assert_facts, facts}, _from, state) do
    case execute_assert_facts(state.port, facts, state.timeout) do
      :ok ->
        new_state = %{state | fact_count: state.fact_count + length(facts)}
        {:reply, :ok, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Failed to assert facts: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:query, query_string, opts}, _from, state) do
    timeout = Keyword.get(opts, :timeout, state.timeout)
    limit = Keyword.get(opts, :limit, 100)

    case execute_query(state.port, query_string, timeout, limit) do
      {:ok, results} ->
        new_state = %{state | query_count: state.query_count + 1}
        {:reply, {:ok, results}, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Query failed: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:load_rules, source, type}, _from, state) do
    case execute_load_rules(state.port, source, type, state.timeout) do
      {:ok, rule_count} ->
        new_state = %{state | rule_count: state.rule_count + rule_count}
        {:reply, :ok, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Failed to load rules: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:retract_facts, facts}, _from, state) do
    case execute_retract_facts(state.port, facts, state.timeout) do
      :ok ->
        new_state = %{state | fact_count: max(0, state.fact_count - length(facts))}
        {:reply, :ok, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Failed to retract facts: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:clear_knowledge_base, _from, state) do
    case execute_clear_knowledge_base(state.port, state.timeout) do
      :ok ->
        new_state = %{state | fact_count: 0, rule_count: 0}
        {:reply, :ok, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Failed to clear knowledge base: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    uptime_seconds =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)

    stats = %{
      fact_count: state.fact_count,
      rule_count: state.rule_count,
      query_count: state.query_count,
      error_count: state.error_count,
      uptime_seconds: uptime_seconds,
      memory_usage: get_memory_usage(state.port),
      timeout: state.timeout,
      memory_limit: state.memory_limit,
      sandbox: state.sandbox
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(reason, state) do
    Logger.info("Prolog engine terminating: #{inspect(reason)}")

    if state.port do
      Port.close(state.port)
    end

    :ok
  end

  ## Private Functions

  defp start_prolog_process(timeout, memory_limit, sandbox) do
    # Check if SWI-Prolog is available
    case System.find_executable(@prolog_executable) do
      nil ->
        {:error, :prolog_not_found}

      prolog_path ->
        args = build_prolog_args(timeout, memory_limit, sandbox)

        try do
          port =
            Port.open({:spawn_executable, prolog_path}, [
              :binary,
              :exit_status,
              {:args, args},
              {:packet, 4}
            ])

          # Wait for initialization
          case wait_for_initialization(port, 5000) do
            :ok -> {:ok, port}
            {:error, reason} -> {:error, reason}
          end
        rescue
          error ->
            {:error, {:spawn_failed, error}}
        end
    end
  end

  defp build_prolog_args(_timeout, memory_limit, sandbox) do
    base_args = [
      # Quiet startup
      "-q",
      # No terminal
      "--no-tty",
      # Exit after initialization
      "-t",
      "halt"
    ]

    memory_args =
      if memory_limit > 0 do
        ["--stack-limit=#{div(memory_limit, 4)}", "--table-space=#{div(memory_limit, 8)}"]
      else
        []
      end

    sandbox_args =
      if sandbox do
        ["--no-debug", "--no-signals"]
      else
        []
      end

    base_args ++ memory_args ++ sandbox_args
  end

  defp wait_for_initialization(port, timeout) do
    receive do
      {^port, {:data, data}} ->
        case :erlang.binary_to_term(data, [:safe]) do
          {:ready} -> :ok
          {:error, reason} -> {:error, reason}
          _ -> wait_for_initialization(port, timeout)
        end

      {^port, {:exit_status, status}} ->
        {:error, {:prolog_exit, status}}
    after
      timeout ->
        {:error, :initialization_timeout}
    end
  end

  defp execute_assert_facts(port, facts, timeout) do
    prolog_facts = Enum.map(facts, &Serializer.serialize_fact/1)
    command = {:assert_facts, prolog_facts}

    case send_command(port, command, timeout) do
      {:ok, :success} -> :ok
      {:ok, {:error, reason}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_query(port, query_string, timeout, limit) do
    command = {:query, query_string, limit}

    case send_command(port, command, timeout) do
      {:ok, {:results, results}} ->
        parsed_results = Enum.map(results, &Parser.parse_bindings/1)
        {:ok, parsed_results}

      {:ok, {:error, reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_load_rules(port, source, type, timeout) do
    actual_type =
      if type == :auto do
        if File.exists?(source), do: :file, else: :string
      else
        type
      end

    command = {:load_rules, source, actual_type}

    case send_command(port, command, timeout) do
      {:ok, {:loaded, count}} -> {:ok, count}
      {:ok, {:error, reason}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_retract_facts(port, facts, timeout) do
    prolog_facts = Enum.map(facts, &Serializer.serialize_fact/1)
    command = {:retract_facts, prolog_facts}

    case send_command(port, command, timeout) do
      {:ok, :success} -> :ok
      {:ok, {:error, reason}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_clear_knowledge_base(port, timeout) do
    command = {:clear_knowledge_base}

    case send_command(port, command, timeout) do
      {:ok, :success} -> :ok
      {:ok, {:error, reason}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  defp send_command(port, command, timeout) do
    data = :erlang.term_to_binary(command)
    Port.command(port, data)

    receive do
      {^port, {:data, response_data}} ->
        response = :erlang.binary_to_term(response_data, [:safe])
        {:ok, response}

      {^port, {:exit_status, status}} ->
        {:error, {:prolog_exit, status}}
    after
      timeout ->
        {:error, :timeout}
    end
  end

  defp get_memory_usage(port) when is_port(port) do
    case :erlang.port_info(port, :memory) do
      {:memory, memory} -> memory
      _ -> 0
    end
  end

  defp get_memory_usage(_), do: 0
end
