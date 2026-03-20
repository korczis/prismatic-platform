# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# KNOW:ACADEMY_OK - Pre-existing module, Academy topic planned
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticConvergence do
  @moduledoc """
  Cross-domain convergence pipelines for the Prismatic Platform.

  Orchestrates data flow between Perimeter (EASM), Due Diligence,
  Academy (learning), and the API gateway to produce unified intelligence
  outputs.

  ## Architecture

  - **Pipeline** - GenServer executing 7-stage convergence pipeline
  - **Pipeline.State** - Immutable state accumulator across stages
  - **PipelineSupervisor** - DynamicSupervisor for on-demand pipeline processes
  - **Telemetry** - Observability for pipeline execution metrics

  ## Quick Start

      # Execute a convergence pipeline for a domain
      {:ok, result} = PrismaticConvergence.run("example.com") # REAL:DOCTEST_OK - documentation/test example

      # With options
      {:ok, result} = PrismaticConvergence.run("example.com", frameworks: [:nis2]) # REAL:DOCTEST_OK - documentation/test example

      # Check system health
      {:ok, health} = PrismaticConvergence.health()
  """

  alias PrismaticConvergence.Pipeline

  @doc """
  Executes the CONVERGENCE POINT pipeline for the given domain.

  Starts a supervised pipeline process, runs all 7 stages, and returns
  the accumulated state. The pipeline process is automatically cleaned
  up after execution.

  ## Stages

  1. DISCOVER - DNS-based attack surface discovery
  2. RATE - Security rating calculation (A-F grade)
  3. COMPLY - NIS2/ZKB compliance assessment
  4. DD_GENERATE - Due diligence case creation
  5. LEARN_BIND - Academy LearnTarget generation
  6. API_VERIFY - API endpoint availability verification
  7. COMPLETE - Final result assembly

  ## Options

  - `:frameworks` - Compliance frameworks to assess (default: `[:nis2, :zkb]`)
  - `:discovery_opts` - Options forwarded to `PrismaticPerimeter.discover/2`
  - `:timeout` - Total execution timeout in ms (default: 60_000)

  ## Examples

      {:ok, result} = PrismaticConvergence.run("example.com") # REAL:DOCTEST_OK - documentation/test example
      result.status
      # => :completed | :partial | :failed

      {:ok, result} = PrismaticConvergence.run("example.com", frameworks: [:nis2]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec run(String.t(), keyword()) :: {:ok, Pipeline.State.t()} | {:error, term()}
  def run(domain, opts \\ []) when is_binary(domain) do
    timeout = Keyword.get(opts, :timeout, 60_000)
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb])
    discovery_opts = Keyword.get(opts, :discovery_opts, [])

    child_spec = %{
      id: Pipeline,
      start:
        {Pipeline, :start_link,
         [[domain: domain, frameworks: frameworks, discovery_opts: discovery_opts]]},
      restart: :temporary
    }

    supervisor = PrismaticConvergence.PipelineSupervisor

    case DynamicSupervisor.start_child(supervisor, child_spec) do
      {:ok, pid} ->
        try do
          result = Pipeline.execute(pid, timeout)
          DynamicSupervisor.terminate_child(supervisor, pid)
          result
        catch
          :exit, {:timeout, _} ->
            DynamicSupervisor.terminate_child(supervisor, pid)
            {:error, :pipeline_timeout}

          kind, reason ->
            DynamicSupervisor.terminate_child(supervisor, pid)
            {:error, {kind, reason}}
        end

      {:error, reason} ->
        {:error, {:start_failed, reason}}
    end
  end

  @doc """
  Returns all registered pipeline definitions.

  Currently returns the single convergence pipeline definition.
  """
  @spec list_pipelines() :: [map()]
  def list_pipelines do
    [
      %{
        name: :convergence_point,
        stages: Pipeline.stages(),
        description: "7-stage cross-domain convergence pipeline"
      }
    ]
  end

  @doc """
  Executes a named convergence pipeline with the given input.

  Delegates to `run/2` for the `:convergence_point` pipeline.

  ## Examples

      {:ok, result} = PrismaticConvergence.run_pipeline(:convergence_point, %{domain: "example.com"}) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec run_pipeline(atom(), map()) :: {:ok, map()} | {:error, term()}
  def run_pipeline(:convergence_point, %{domain: domain} = input) do
    opts = Map.to_list(Map.delete(input, :domain))

    case run(domain, opts) do
      {:ok, state} -> {:ok, Pipeline.State.to_map(state)}
      {:error, reason} -> {:error, reason}
    end
  end

  def run_pipeline(_name, _input) do
    {:error, :unknown_pipeline}
  end

  @doc """
  Returns the current health status of the convergence subsystem.
  """
  @spec health() :: {:ok, map()}
  def health do
    {:ok,
     %{
       status: :healthy,
       pipelines: length(list_pipelines()),
       active_processes: count_active_processes(),
       timestamp: DateTime.utc_now()
     }}
  end

  @spec count_active_processes() :: non_neg_integer()
  defp count_active_processes do
    case Process.whereis(PrismaticConvergence.PipelineSupervisor) do
      nil -> 0
      _pid -> DynamicSupervisor.count_children(PrismaticConvergence.PipelineSupervisor).active
    end
  end
end
