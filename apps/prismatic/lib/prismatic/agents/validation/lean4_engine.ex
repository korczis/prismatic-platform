defmodule Prismatic.Agents.Validation.Lean4Engine do
  @moduledoc """
  Lean 4 Language Server Protocol integration for formal proof verification.

  This module provides a safe interface to Lean 4 for the Prismatic
  validation system, handling theorem compilation, proof verification, and
  result parsing with comprehensive error handling.

  ## Features

  - **LSP Integration**: Communicates with Lean 4 via Language Server Protocol
  - **Proof Verification**: Compile and verify Lean 4 proofs with error handling
  - **Theorem Management**: Load and manage domain-specific theorem libraries
  - **Type Checking**: Leverage Lean 4's dependent type system for correctness
  - **Performance Monitoring**: Track proof verification time and memory usage
  - **Proof Synthesis**: Automatic proof search using tactics

  ## Usage

      # Start the Lean 4 engine
      {:ok, engine} = Lean4Engine.start_link()

      # Load theorem library
      :ok = Lean4Engine.load_library(engine, "financial_math")

      # Verify a theorem
      theorem = "theorem simple_add : 2 + 2 = 4 := by norm_num"
      {:ok, result} = Lean4Engine.verify_theorem(engine, theorem)

      # Synthesize proof
      proposition = "∀ x : ℕ, x + 0 = x"
      {:ok, proof} = Lean4Engine.synthesize_proof(engine, proposition)

  ## Configuration

  The engine can be configured with:
  - `:timeout` - Proof verification timeout (default: 60 seconds)
  - `:memory_limit` - Memory limit for Lean 4 process (default: 512MB)
  - `:max_search_depth` - Maximum proof search depth (default: 10)
  - `:library_path` - Path to theorem libraries
  """

  use GenServer
  require Logger

  alias Prismatic.Agents.Validation.Lean4Engine.LSPClient

  @default_timeout :timer.seconds(60)
  # 512MB
  @default_memory_limit 512 * 1024 * 1024
  @default_search_depth 10
  @lean4_executable "lean"

  defstruct [
    :lsp_client,
    :timeout,
    :memory_limit,
    :max_search_depth,
    :library_path,
    :loaded_libraries,
    :theorem_count,
    :proof_count,
    :verification_count,
    :error_count,
    :started_at,
    :performance_stats
  ]

  ## Client API

  @doc """
  Starts the Lean 4 engine GenServer.

  ## Options

  - `:timeout` - Proof verification timeout in milliseconds (default: 60000)
  - `:memory_limit` - Memory limit in bytes (default: 512MB)
  - `:max_search_depth` - Maximum proof search depth (default: 10)
  - `:library_path` - Path to theorem libraries (default: "priv/lean4/libraries")
  - `:name` - GenServer name (optional)

  ## Examples

      {:ok, pid} = Lean4Engine.start_link()
      {:ok, pid} = Lean4Engine.start_link(timeout: 120_000, name: :lean4_verifier)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Verifies a Lean 4 theorem and returns the verification result.

  ## Parameters

  - `engine` - Lean4Engine GenServer pid or name
  - `theorem` - Lean 4 theorem string
  - `opts` - Verification options (optional)

  ## Options

  - `:timeout` - Verification timeout override
  - `:check_types` - Enable type checking (default: true)
  - `:generate_certificate` - Generate proof certificate (default: true)

  ## Examples

      theorem = "theorem add_comm (a b : ℕ) : a + b = b + a := by ring"
      {:ok, result} = Lean4Engine.verify_theorem(engine, theorem)
      # => %{
      #   status: :verified,
      #   theorem_name: "add_comm",
      #   type_signature: "ℕ → ℕ → Prop",
      #   proof_certificate: "...",
      #   verification_time_ms: 150
      # }
  """
  @spec verify_theorem(GenServer.server(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec verify_theorem(term(), term(), term()) :: term()
  def verify_theorem(engine, theorem, opts \\ []) do
    GenServer.call(engine, {:verify_theorem, theorem, opts}, 5_000)
  end

  @doc """
  Synthesizes a proof for a given proposition using automatic tactics.

  ## Parameters

  - `engine` - Lean4Engine GenServer pid or name
  - `proposition` - Mathematical proposition to prove
  - `opts` - Synthesis options (optional)

  ## Options

  - `:tactics` - List of tactics to try (default: ["simp", "ring", "norm_num", "tauto"])
  - `:max_depth` - Maximum search depth override
  - `:timeout` - Synthesis timeout override

  ## Examples

      proposition = "∀ x : ℕ, x + 0 = x"
      {:ok, proof} = Lean4Engine.synthesize_proof(engine, proposition)
      # => %{
      #   proposition: "∀ x : ℕ, x + 0 = x",
      #   proof: "by simp",
      #   tactics_used: ["simp"],
      #   synthesis_time_ms: 50
      # }
  """
  @spec synthesize_proof(GenServer.server(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  @spec synthesize_proof(term(), term(), term()) :: term()
  def synthesize_proof(engine, proposition, opts \\ []) do
    GenServer.call(engine, {:synthesize_proof, proposition, opts}, 5_000)
  end

  @doc """
  Loads a domain-specific theorem library.

  ## Parameters

  - `engine` - Lean4Engine GenServer pid or name
  - `library_name` - Name of the library to load
  - `opts` - Loading options (optional)

  ## Options

  - `:force_reload` - Force reload if already loaded (default: false)
  - `:validate_theorems` - Validate all theorems after loading (default: true)

  ## Examples

      :ok = Lean4Engine.load_library(engine, "financial_math")
      :ok = Lean4Engine.load_library(engine, "legal_reasoning", validate_theorems: false)
  """
  @spec load_library(GenServer.server(), String.t(), keyword()) :: :ok | {:error, term()}
  def load_library(engine, library_name, opts \\ []) do
    GenServer.call(engine, {:load_library, library_name, opts}, 5_000)
  end

  @doc """
  Performs type checking on a Lean 4 expression.

  ## Parameters

  - `engine` - Lean4Engine GenServer pid or name
  - `expression` - Lean 4 expression to type check
  - `expected_type` - Expected type (optional)

  ## Examples

      {:ok, type_info} = Lean4Engine.check_types(engine, "2 + 2")
      # => %{expression: "2 + 2", type: "ℕ", well_typed: true}

      {:ok, type_info} = Lean4Engine.check_types(engine, "2 + 2", "ℕ")
      # => %{expression: "2 + 2", expected_type: "ℕ", actual_type: "ℕ", type_matches: true}
  """
  @spec check_types(GenServer.server(), String.t(), String.t() | nil) ::
          {:ok, map()} | {:error, term()}
  @spec check_types(term(), term(), term()) :: term()
  def check_types(engine, expression, expected_type \\ nil) do
    GenServer.call(engine, {:check_types, expression, expected_type}, 5_000)
  end

  @doc """
  Validates compliance assertions using formal verification.

  ## Parameters

  - `engine` - Lean4Engine GenServer pid or name
  - `assertions` - List of compliance assertions to verify
  - `domain` - Compliance domain (e.g., "gdpr", "kyc_aml", "financial_regulations")

  ## Examples

      assertions = [
        "data_subject_consent_obtained(user_123)",
        "data_processing_lawful_basis(legitimate_interest)",
        "data_retention_period_compliant(user_123, 24_months)"
      ]
      {:ok, result} = Lean4Engine.validate_compliance(engine, assertions, "gdpr")
  """
  @spec validate_compliance(GenServer.server(), [String.t()], String.t()) ::
          {:ok, map()} | {:error, term()}
  @spec validate_compliance(term(), term(), term()) :: :ok | {:error, term()}
  def validate_compliance(engine, assertions, domain) do
    GenServer.call(engine, {:validate_compliance, assertions, domain}, 5_000)
  end

  @doc """
  Gets engine statistics and performance metrics.

  ## Examples

      {:ok, stats} = Lean4Engine.get_stats(engine)
      # => %{
      #   theorem_count: 150,
      #   proof_count: 89,
      #   verification_count: 234,
      #   error_count: 3,
      #   loaded_libraries: ["financial_math", "legal_reasoning"],
      #   uptime_seconds: 3600,
      #   memory_usage: 128_000_000,
      #   avg_verification_time_ms: 245.7
      # }
  """
  @spec get_stats(GenServer.server()) :: {:ok, map()} | {:error, term()}
  def get_stats(engine) do
    GenServer.call(engine, :get_stats, 5_000)
  end

  @doc """
  Stops the Lean 4 engine gracefully.

  ## Examples

      :ok = Lean4Engine.stop(engine)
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
    max_search_depth = Keyword.get(opts, :max_search_depth, @default_search_depth)
    library_path = Keyword.get(opts, :library_path, "priv/lean4/libraries")

    case start_lean4_lsp_client(timeout, memory_limit) do
      {:ok, lsp_client} ->
        state = %__MODULE__{
          lsp_client: lsp_client,
          timeout: timeout,
          memory_limit: memory_limit,
          max_search_depth: max_search_depth,
          library_path: library_path,
          loaded_libraries: MapSet.new(),
          theorem_count: 0,
          proof_count: 0,
          verification_count: 0,
          error_count: 0,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          performance_stats: %{
            total_verification_time_ms: 0,
            avg_verification_time_ms: 0.0,
            max_verification_time_ms: 0,
            min_verification_time_ms: :infinity
          }
        }

        Logger.info("Lean 4 engine started with PID #{inspect(self())}")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to start Lean 4 engine: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:verify_theorem, theorem, opts}, _from, state) do
    timeout = Keyword.get(opts, :timeout, state.timeout)
    check_types = Keyword.get(opts, :check_types, true)
    generate_certificate = Keyword.get(opts, :generate_certificate, true)

    start_time = System.monotonic_time(:millisecond)

    case execute_theorem_verification(
           state.lsp_client,
           theorem,
           timeout,
           check_types,
           generate_certificate
         ) do
      {:ok, result} ->
        verification_time = System.monotonic_time(:millisecond) - start_time

        new_stats = update_performance_stats(state.performance_stats, verification_time)

        new_state = %{
          state
          | verification_count: state.verification_count + 1,
            performance_stats: new_stats
        }

        result_with_timing = Map.put(result, :verification_time_ms, verification_time)
        {:reply, {:ok, result_with_timing}, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Theorem verification failed: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:synthesize_proof, proposition, opts}, _from, state) do
    tactics = Keyword.get(opts, :tactics, ["simp", "ring", "norm_num", "tauto", "omega"])
    max_depth = Keyword.get(opts, :max_depth, state.max_search_depth)
    timeout = Keyword.get(opts, :timeout, state.timeout)

    start_time = System.monotonic_time(:millisecond)

    case execute_proof_synthesis(state.lsp_client, proposition, tactics, max_depth, timeout) do
      {:ok, result} ->
        synthesis_time = System.monotonic_time(:millisecond) - start_time

        new_state = %{state | proof_count: state.proof_count + 1}
        result_with_timing = Map.put(result, :synthesis_time_ms, synthesis_time)
        {:reply, {:ok, result_with_timing}, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Proof synthesis failed: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:load_library, library_name, opts}, _from, state) do
    force_reload = Keyword.get(opts, :force_reload, false)
    validate_theorems = Keyword.get(opts, :validate_theorems, true)

    if MapSet.member?(state.loaded_libraries, library_name) and not force_reload do
      {:reply, {:ok, :already_loaded}, state}
    else
      case execute_library_loading(
             state.lsp_client,
             library_name,
             state.library_path,
             validate_theorems
           ) do
        {:ok, theorem_count} ->
          new_loaded = MapSet.put(state.loaded_libraries, library_name)

          new_state = %{
            state
            | loaded_libraries: new_loaded,
              theorem_count: state.theorem_count + theorem_count
          }

          {:reply, :ok, new_state}

        {:error, reason} ->
          new_state = %{state | error_count: state.error_count + 1}
          Logger.error("Library loading failed: #{inspect(reason)}")
          {:reply, {:error, reason}, new_state}
      end
    end
  end

  @impl true
  def handle_call({:check_types, expression, expected_type}, _from, state) do
    case execute_type_checking(state.lsp_client, expression, expected_type, state.timeout) do
      {:ok, type_info} ->
        {:reply, {:ok, type_info}, state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Type checking failed: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:validate_compliance, assertions, domain}, _from, state) do
    case execute_compliance_validation(state.lsp_client, assertions, domain, state.timeout) do
      {:ok, validation_result} ->
        new_state = %{state | verification_count: state.verification_count + 1}
        {:reply, {:ok, validation_result}, new_state}

      {:error, reason} ->
        new_state = %{state | error_count: state.error_count + 1}
        Logger.error("Compliance validation failed: #{inspect(reason)}")
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    uptime_seconds =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)

    stats = %{
      theorem_count: state.theorem_count,
      proof_count: state.proof_count,
      verification_count: state.verification_count,
      error_count: state.error_count,
      loaded_libraries: MapSet.to_list(state.loaded_libraries),
      uptime_seconds: uptime_seconds,
      memory_usage: get_memory_usage(),
      timeout: state.timeout,
      memory_limit: state.memory_limit,
      max_search_depth: state.max_search_depth,
      performance_stats: state.performance_stats
    }

    {:reply, {:ok, stats}, state}
  end

  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(reason, state) do
    Logger.info("Lean 4 engine terminating: #{inspect(reason)}")

    if state.lsp_client do
      LSPClient.stop(state.lsp_client)
    end

    :ok
  end

  ## Private Functions

  defp start_lean4_lsp_client(timeout, memory_limit) do
    # Check if Lean 4 is available
    case System.find_executable(@lean4_executable) do
      nil ->
        {:error, :lean4_not_found}

      lean4_path ->
        case LSPClient.start_link(lean4_path, timeout, memory_limit) do
          {:ok, client_pid} ->
            # Initialize with basic setup
            case LSPClient.initialize(client_pid) do
              :ok -> {:ok, client_pid}
              {:error, reason} -> {:error, reason}
            end

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp execute_theorem_verification(
         lsp_client,
         theorem,
         timeout,
         check_types,
         generate_certificate
       ) do
    # Parse theorem to extract name and content
    case parse_theorem(theorem) do
      {:ok, theorem_info} ->
        # Send theorem to Lean 4 via LSP
        case LSPClient.verify_theorem(lsp_client, theorem_info, timeout) do
          {:ok, verification_result} ->
            result = %{
              status: :verified,
              theorem_name: theorem_info.name,
              type_signature: verification_result.type_signature,
              proof_certificate:
                if(generate_certificate, do: verification_result.proof_certificate, else: nil),
              type_check_passed:
                if(check_types, do: verification_result.type_check_passed, else: true)
            }

            {:ok, result}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp execute_proof_synthesis(lsp_client, proposition, tactics, max_depth, timeout) do
    case LSPClient.synthesize_proof(lsp_client, proposition, tactics, max_depth, timeout) do
      {:ok, synthesis_result} ->
        result = %{
          proposition: proposition,
          proof: synthesis_result.proof,
          tactics_used: synthesis_result.tactics_used,
          search_depth: synthesis_result.search_depth
        }

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_library_loading(lsp_client, library_name, library_path, validate_theorems) do
    library_file = Path.join(library_path, "#{library_name}.lean")

    case File.exists?(library_file) do
      true ->
        case LSPClient.load_library(lsp_client, library_file, validate_theorems) do
          {:ok, theorem_count} -> {:ok, theorem_count}
          {:error, reason} -> {:error, reason}
        end

      false ->
        {:error, {:library_not_found, library_file}}
    end
  end

  defp execute_type_checking(lsp_client, expression, expected_type, timeout) do
    case LSPClient.check_types(lsp_client, expression, timeout) do
      {:ok, type_result} ->
        result = %{
          expression: expression,
          type: type_result.actual_type,
          well_typed: type_result.well_typed
        }

        result =
          if expected_type do
            Map.merge(result, %{
              expected_type: expected_type,
              type_matches: type_result.actual_type == expected_type
            })
          else
            result
          end

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_compliance_validation(lsp_client, assertions, domain, timeout) do
    # Load domain-specific compliance library if not already loaded
    compliance_library = "compliance_#{domain}"

    case LSPClient.validate_compliance(lsp_client, assertions, compliance_library, timeout) do
      {:ok, validation_result} ->
        result = %{
          domain: domain,
          assertions_count: length(assertions),
          valid_assertions: validation_result.valid_count,
          invalid_assertions: validation_result.invalid_count,
          compliance_status: validation_result.overall_status,
          violations: validation_result.violations,
          confidence: validation_result.confidence
        }

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_theorem(theorem_string) do
    # Simple theorem parsing - extract name and content
    case Regex.run(~r/theorem\s+(\w+).*?:(.+?)(?:by|:=)(.*)$/s, theorem_string) do
      [_, name, type_sig, proof] ->
        {:ok,
         %{
           name: String.trim(name),
           type_signature: String.trim(type_sig),
           proof: String.trim(proof),
           full_theorem: theorem_string
         }}

      nil ->
        {:error, :invalid_theorem_format}
    end
  end

  defp update_performance_stats(stats, verification_time) do
    new_total = stats.total_verification_time_ms + verification_time

    new_count =
      if stats.avg_verification_time_ms == 0.0,
        do: 1,
        else: round(new_total / stats.avg_verification_time_ms)

    new_avg = new_total / (new_count + 1)
    new_max = max(stats.max_verification_time_ms, verification_time)

    new_min =
      if stats.min_verification_time_ms == :infinity do
        verification_time
      else
        min(stats.min_verification_time_ms, verification_time)
      end

    %{
      total_verification_time_ms: new_total,
      avg_verification_time_ms: new_avg,
      max_verification_time_ms: new_max,
      min_verification_time_ms: new_min
    }
  end

  defp get_memory_usage do
    case :erlang.memory(:total) do
      memory when is_integer(memory) -> memory
      _ -> 0
    end
  end
end
