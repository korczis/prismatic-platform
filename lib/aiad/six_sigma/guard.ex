defmodule AIAD.SixSigma.Guard do
  @moduledoc """
  Guard module for protecting mix tasks with SIX SIGMA gates.

  Use this to wrap any mix task with mandatory quality enforcement.
  Gates run BEFORE the task executes - if gates fail, task is blocked.

  ## Usage

      defmodule Mix.Tasks.MyTask do
        use Mix.Task
        use AIAD.SixSigma.Guard, gates: [:compilation, :format]

        @impl Mix.Task
        def run(args) do
          # This only runs if gates pass
          do_work(args)
        end
      end

  ## Available Gates

  - `:compilation` - Zero warnings compilation
  - `:format` - Code formatting check
  - `:credo_strict` - Full Credo analysis
  - `:memory_safety` - No unsafe String.to_atom
  - `:timing_patterns` - No blocking sleep in lib/
  - `:tests` - Test suite must pass
  - `:coverage` - Coverage threshold check
  - `:dialyzer` - Type analysis

  ## Options

  - `gates`: List of gate atoms to run (required)
  - `fail_fast`: Stop on first failure (default: true)
  - `verbose`: Show detailed output (default: false)
  - `audit`: Log execution to audit trail (default: true)

  ## NO MERCY, NO DOUBTS

  This guard implements the NO MERCY, NO DOUBTS doctrine:
  - No bypass flags
  - Immediate blocking on failure
  - Complete audit trail
  """

  alias AIAD.SixSigma.Audit
  alias AIAD.SixSigma.Gate

  @doc """
  Use macro for mix task protection.
  """
  defmacro __using__(opts) do
    gates = Keyword.get(opts, :gates, [:compilation, :format])
    fail_fast = Keyword.get(opts, :fail_fast, true)
    verbose = Keyword.get(opts, :verbose, false)
    audit = Keyword.get(opts, :audit, true)

    quote do
      @before_compile AIAD.SixSigma.Guard
      @six_sigma_gates unquote(gates)
      @six_sigma_fail_fast unquote(fail_fast)
      @six_sigma_verbose unquote(verbose)
      @six_sigma_audit unquote(audit)
    end
  end

  @doc false
  defmacro __before_compile__(_env) do
    quote do
      defoverridable run: 1

      def run(args) do
        case AIAD.SixSigma.Guard.verify_gates(
               @six_sigma_gates,
               fail_fast: @six_sigma_fail_fast,
               verbose: @six_sigma_verbose,
               audit: @six_sigma_audit,
               task: __MODULE__
             ) do
          :ok ->
            super(args)

          {:error, failures} ->
            Mix.shell().error("")
            Mix.shell().error("AIAD SIX SIGMA GUARD: Task blocked")
            Mix.shell().error("Task: #{inspect(__MODULE__)}")
            Mix.shell().error("Failed gates: #{Enum.join(failures, ", ")}")
            Mix.shell().error("")
            Mix.shell().error("NO MERCY, NO DOUBTS - Fix violations before proceeding.")
            Mix.shell().error("")
            exit({:shutdown, 1})
        end
      end
    end
  end

  @doc """
  Verify that all specified gates pass.

  Returns `:ok` if all gates pass, `{:error, failures}` otherwise.
  """
  @spec verify_gates(list(atom()), keyword()) :: :ok | {:error, list(atom())}
  def verify_gates(gates, opts \\ []) do
    fail_fast = Keyword.get(opts, :fail_fast, true)
    verbose = Keyword.get(opts, :verbose, false)
    audit = Keyword.get(opts, :audit, true)
    task = Keyword.get(opts, :task, :unknown)

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("AIAD SIX SIGMA Guard")
      Mix.shell().info("====================")
      Mix.shell().info("Task: #{inspect(task)}")
      Mix.shell().info("Gates: #{Enum.join(gates, ", ")}")
      Mix.shell().info("")
    end

    results = Gate.run_all(gates, fail_fast: fail_fast, verbose: verbose)

    failures =
      results
      |> Enum.filter(&(&1.status == :fail))
      |> Enum.map(& &1.id)

    # Audit the guard execution
    if audit do
      audit_guard_execution(task, gates, results, failures)
    end

    if Enum.empty?(failures) do
      if verbose do
        Mix.shell().info("")
        Mix.shell().info("All gates passed - proceeding with task")
        Mix.shell().info("")
      end

      :ok
    else
      {:error, failures}
    end
  end

  @doc """
  Quick verification for a single gate.
  """
  @spec verify_gate(atom()) :: :ok | {:error, atom()}
  def verify_gate(gate_id) do
    result = Gate.run(gate_id)

    if result.status == :pass do
      :ok
    else
      {:error, gate_id}
    end
  end

  @doc """
  Check if gates would pass without blocking.

  Useful for pre-flight checks.
  """
  @spec check_gates(list(atom())) :: {:ok, list(map())} | {:error, list(atom()), list(map())}
  def check_gates(gates) do
    results = Gate.run_all(gates, fail_fast: false, verbose: false)

    failures =
      results
      |> Enum.filter(&(&1.status == :fail))
      |> Enum.map(& &1.id)

    if Enum.empty?(failures) do
      {:ok, results}
    else
      {:error, failures, results}
    end
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp audit_guard_execution(task, gates, results, failures) do
    passed = Enum.count(results, &(&1.status == :pass))
    failed = Enum.count(results, &(&1.status == :fail))

    total_duration =
      results
      |> Enum.map(& &1.duration_ms)
      |> Enum.sum()

    report = %{
      mode: "guard",
      duration_ms: total_duration,
      gates: results,
      summary: %{
        total_gates: length(gates),
        passed: passed,
        failed: failed,
        score: if(failed == 0, do: 100, else: round(passed / length(gates) * 100)),
        exit_code: if(failed == 0, do: 0, else: 1),
        verdict: if(failed == 0, do: "PASS", else: "BLOCKED")
      },
      metadata: %{
        task: inspect(task),
        guard_type: "mix_task"
      }
    }

    Audit.log_execution(report)

    # Log individual failures
    Enum.each(failures, fn gate_id ->
      gate_result = Enum.find(results, &(&1.id == gate_id))
      Audit.log_failure(gate_id, gate_result.violations)
    end)
  end
end
