# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticConvergence.Pipeline do
  @moduledoc """
  CONVERGENCE POINT Pipeline GenServer.

  Orchestrates the 7-stage end-to-end demonstration pipeline that flows data
  across Perimeter (EASM), Due Diligence, Academy (learning), and the API
  gateway to produce unified intelligence outputs.

  ## Pipeline Stages

  1. **DISCOVER** - `PrismaticPerimeter.discover/2` (real DNS discovery)
  2. **RATE** - `PrismaticPerimeter.security_rating/2` (security grade A-F)
  3. **COMPLY** - `PrismaticPerimeter.assess_compliance/3` (NIS2/ZKB)
  4. **DD_GENERATE** - Create DD case from pipeline data
  5. **LEARN_BIND** - Generate LearnTarget structs for academy integration
  6. **API_VERIFY** - Confirm API endpoint exposure
  7. **COMPLETE** - Assemble final convergence result

  ## Architecture

  Each pipeline runs as a supervised GenServer under the PipelineSupervisor
  (DynamicSupervisor). Stages execute sequentially since each depends on
  output from previous stages. The pipeline enforces a 60-second total budget
  with a 25-second DNS timeout.

  On stage failure the pipeline records the error and continues with partial
  results (graceful degradation). The final result contains all available data
  plus a list of stage errors for transparency.

  ## Telemetry

  Every stage emits telemetry events under:

  - `[:prismatic_convergence, :pipeline, :stage, :start]`
  - `[:prismatic_convergence, :pipeline, :stage, :stop]`
  - `[:prismatic_convergence, :pipeline, :stage, :exception]`

  ## Usage

      {:ok, pid} = PrismaticConvergence.Pipeline.start_link(domain: "example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = PrismaticConvergence.Pipeline.execute(pid)

  Or via the facade:

      {:ok, result} = PrismaticConvergence.run("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  use GenServer

  require Logger

  alias PrismaticConvergence.Pipeline.State

  @type stage ::
          :discover | :rate | :comply | :dd_generate | :learn_bind | :api_verify | :complete

  @type pipeline_status :: :idle | :running | :completed | :failed | :partial

  @stages [:discover, :rate, :comply, :dd_generate, :learn_bind, :api_verify, :complete]

  @total_timeout_ms 60_000
  @dns_timeout_ms Application.compile_env(:prismatic_convergence, :dns_timeout_ms, 25_000)

  # ---------------------------------------------------------------------------
  # Client API
  # ---------------------------------------------------------------------------

  @doc """
  Starts a pipeline process linked to the caller.

  ## Options

  - `:domain` - Target domain for discovery (required)
  - `:frameworks` - Compliance frameworks to assess (default: `[:nis2, :zkb]`)
  - `:discovery_opts` - Options forwarded to `PrismaticPerimeter.discover/2`
  - `:name` - Optional process name registration

  ## Examples

      {:ok, pid} = Pipeline.start_link(domain: "example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, pid} = Pipeline.start_link(domain: "example.com", frameworks: [:nis2]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    {name_opts, init_opts} =
      case Keyword.pop(opts, :name) do
        {nil, rest} -> {[], rest}
        {name, rest} -> {[name: name], rest}
      end

    GenServer.start_link(__MODULE__, init_opts, name_opts)
  end

  @doc """
  Executes the pipeline synchronously and returns the result.

  Blocks until all stages complete or the total timeout is reached.

  ## Examples

      {:ok, pid} = Pipeline.start_link(domain: "example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Pipeline.execute(pid)
  """
  @spec execute(GenServer.server(), timeout()) :: {:ok, State.t()} | {:error, term()}
  def execute(server, timeout \\ @total_timeout_ms) do
    GenServer.call(server, :execute, timeout + 5_000)
  end

  @doc """
  Returns the current state of the pipeline process.
  """
  @spec get_state(GenServer.server()) :: {:ok, State.t()}
  def get_state(server) do
    GenServer.call(server, :get_state)
  end

  @doc """
  Returns the ordered list of pipeline stages.
  """
  @spec stages() :: [stage()]
  def stages, do: @stages

  # ---------------------------------------------------------------------------
  # GenServer callbacks
  # ---------------------------------------------------------------------------

  @impl true
  @spec init(keyword()) :: {:ok, State.t()} | {:stop, term()}
  def init(opts) do
    domain = Keyword.fetch!(opts, :domain)
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb])
    discovery_opts = Keyword.get(opts, :discovery_opts, [])

    state =
      State.new(
        domain: domain,
        frameworks: frameworks,
        discovery_opts: discovery_opts
      )

    {:ok, state}
  end

  @impl true
  def handle_call(:execute, _from, %State{status: :running} = state) do
    {:reply, {:error, :already_running}, state}
  end

  def handle_call(:execute, _from, %State{} = state) do
    started_at = System.monotonic_time(:millisecond)

    emit_pipeline_start(state)

    state = %{state | status: :running, started_at: started_at}

    final_state =
      Enum.reduce(@stages, state, fn stage, acc ->
        elapsed = System.monotonic_time(:millisecond) - started_at

        if elapsed >= @total_timeout_ms do
          record_stage_error(acc, stage, :total_timeout_exceeded)
        else
          execute_stage(stage, acc, started_at)
        end
      end)

    final_state = finalize(final_state, started_at)

    emit_pipeline_stop(final_state)

    {:reply, {:ok, final_state}, final_state}
  end

  def handle_call(:get_state, _from, state) do
    {:reply, {:ok, state}, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ---------------------------------------------------------------------------
  # Stage execution
  # ---------------------------------------------------------------------------

  @spec execute_stage(stage(), State.t(), integer()) :: State.t()
  defp execute_stage(stage, state, pipeline_started_at) do
    stage_start = System.monotonic_time(:millisecond)
    emit_stage_start(stage, state)

    try do
      result = run_stage(stage, state)

      stage_duration = System.monotonic_time(:millisecond) - stage_start

      case result do
        {:ok, updated_state} ->
          updated_state
          |> State.record_timing(stage, stage_duration)
          |> State.set_current_stage(next_stage(stage))
          |> tap(fn s -> emit_stage_stop(stage, s, stage_duration) end)

        {:error, reason} ->
          state
          |> record_stage_error(stage, reason)
          |> State.record_timing(stage, stage_duration)
          |> State.set_current_stage(next_stage(stage))
          |> tap(fn s -> emit_stage_stop(stage, s, stage_duration) end)
      end
    rescue
      exception ->
        handle_stage_failure(
          stage, state, {:exception, Exception.message(exception)},
          stage_start, pipeline_started_at
        )
    catch
      :exit, reason ->
        handle_stage_failure(
          stage, state, {:exit, inspect(reason)},
          stage_start, pipeline_started_at
        )

      kind, reason ->
        handle_stage_failure(
          stage, state, {kind, inspect(reason)},
          stage_start, pipeline_started_at
        )
    end
  end

  @spec handle_stage_failure(stage(), State.t(), term(), integer(), integer()) :: State.t()
  defp handle_stage_failure(stage, state, error_reason, stage_start, pipeline_started_at) do
    stage_duration = System.monotonic_time(:millisecond) - stage_start
    elapsed = System.monotonic_time(:millisecond) - pipeline_started_at

    Logger.warning(
      "Pipeline stage #{stage} failed after #{elapsed}ms: #{inspect(error_reason)}"
    )

    emit_stage_stop(stage, state, stage_duration)

    state
    |> record_stage_error(stage, error_reason)
    |> State.record_timing(stage, stage_duration)
    |> State.set_current_stage(next_stage(stage))
  end

  # ---------------------------------------------------------------------------
  # Stage implementations
  # ---------------------------------------------------------------------------

  @spec run_stage(stage(), State.t()) :: {:ok, State.t()} | {:error, term()}
  defp run_stage(:discover, state) do
    opts = Keyword.merge(state.discovery_opts, timeout: @dns_timeout_ms)

    case PrismaticPerimeter.discover(state.domain, opts) do
      {:ok, surface} ->
        {:ok, %{state | surface: surface}}

      {:error, reason} ->
        {:error, {:discover_failed, reason}}
    end
  end

  defp run_stage(:rate, state) do
    case PrismaticPerimeter.security_rating(state.domain, []) do
      {:ok, rating} ->
        {:ok, %{state | rating: rating}}

      {:error, reason} ->
        {:error, {:rating_failed, reason}}
    end
  end

  defp run_stage(:comply, state) do
    case PrismaticPerimeter.assess_compliance(state.domain, state.frameworks, []) do
      {:ok, compliance} ->
        {:ok, %{state | compliance: compliance}}

      {:error, reason} ->
        {:error, {:compliance_failed, reason}}
    end
  end

  defp run_stage(:dd_generate, state) do
    case_name = "Convergence: #{state.domain}"

    attrs = %{
      description: build_case_description(state),
      tags: ["convergence", "automated", state.domain],
      metadata: %{
        pipeline_id: state.id,
        domain: state.domain,
        has_surface: state.surface != nil,
        has_rating: state.rating != nil,
        has_compliance: state.compliance != nil
      }
    }

    case PrismaticDd.create_case(case_name, attrs) do
      {:ok, dd_case} ->
        {:ok, %{state | dd_case: dd_case}}

      {:error, reason} ->
        {:error, {:dd_generate_failed, reason}}
    end
  end

  defp run_stage(:learn_bind, state) do
    targets = build_learn_targets(state)
    {:ok, %{state | learn_targets: targets}}
  end

  defp run_stage(:api_verify, state) do
    endpoints = verify_api_endpoints()
    {:ok, %{state | api_endpoints: endpoints}}
  end

  defp run_stage(:complete, state) do
    {:ok, %{state | status: :completed}}
  end

  # ---------------------------------------------------------------------------
  # Learn target generation
  # ---------------------------------------------------------------------------

  @spec build_learn_targets(State.t()) :: [PrismaticAcademy.LearnTarget.t()]
  defp build_learn_targets(state) do
    base_targets = [
      PrismaticAcademy.LearnTarget.new(:glossary, "attack-surface",
        context: %{domain: state.domain}
      ),
      PrismaticAcademy.LearnTarget.new(:concept, "security-rating",
        context: %{domain: state.domain}
      ),
      PrismaticAcademy.LearnTarget.new(:pattern, "convergence-pipeline",
        context: %{pipeline_id: state.id}
      )
    ]

    compliance_targets =
      Enum.map(state.frameworks, fn framework ->
        PrismaticAcademy.LearnTarget.new(:glossary, "#{framework}-compliance",
          context: %{domain: state.domain, framework: framework}
        )
      end)

    api_target =
      if state.api_endpoints != nil and length(state.api_endpoints) > 0 do
        [
          PrismaticAcademy.LearnTarget.new(:api_endpoint, "perimeter-discover",
            context: %{domain: state.domain}
          )
        ]
      else
        []
      end

    base_targets ++ compliance_targets ++ api_target
  end

  # ---------------------------------------------------------------------------
  # API endpoint verification
  # ---------------------------------------------------------------------------

  @spec verify_api_endpoints() :: [map()]
  defp verify_api_endpoints do
    target_endpoints = [
      {"prismatic_perimeter", "discover"},
      {"prismatic_perimeter", "security_rating"},
      {"prismatic_perimeter", "assess_compliance"},
      {"prismatic_dd", "create_case"},
      {"prismatic_convergence", "run"}
    ]

    Enum.reduce(target_endpoints, [], fn {app, action}, acc ->
      # Runtime dispatch to avoid compile-order dependency on PrismaticApi
      case apply(PrismaticApi, :lookup, [app, action]) do
        {:ok, endpoint} ->
          [%{app: app, action: action, status: :available, endpoint: endpoint} | acc]

        {:error, :not_found} ->
          [%{app: app, action: action, status: :not_found, endpoint: nil} | acc]
      end
    end)
    |> Enum.reverse()
  rescue
    _ -> []
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  @spec build_case_description(State.t()) :: String.t()
  defp build_case_description(state) do
    parts = ["Automated convergence pipeline for domain: #{state.domain}."]

    parts =
      if state.surface do
        parts ++ ["Attack surface discovered."]
      else
        parts ++ ["Attack surface discovery failed or pending."]
      end

    parts =
      if state.rating do
        parts ++ ["Security rating calculated."]
      else
        parts ++ ["Security rating unavailable."]
      end

    parts =
      if state.compliance do
        parts ++ ["Compliance assessed for: #{Enum.join(state.frameworks, ", ")}."]
      else
        parts ++ ["Compliance assessment unavailable."]
      end

    Enum.join(parts, " ")
  end

  @spec record_stage_error(State.t(), stage(), term()) :: State.t()
  defp record_stage_error(state, stage, reason) do
    State.record_error(state, stage, reason)
  end

  @spec finalize(State.t(), integer()) :: State.t()
  defp finalize(state, started_at) do
    total_duration = System.monotonic_time(:millisecond) - started_at

    status =
      cond do
        state.errors == %{} -> :completed
        map_size(state.errors) == length(@stages) -> :failed
        true -> :partial
      end

    %{state | status: status, total_duration_ms: total_duration}
  end

  @spec next_stage(stage()) :: stage() | nil
  defp next_stage(stage) do
    case Enum.drop_while(@stages, &(&1 != stage)) do
      [^stage, next | _] -> next
      _ -> nil
    end
  end

  # ---------------------------------------------------------------------------
  # Telemetry emission
  # ---------------------------------------------------------------------------

  @spec emit_pipeline_start(State.t()) :: :ok
  defp emit_pipeline_start(state) do
    :telemetry.execute(
      [:prismatic_convergence, :pipeline, :start],
      %{system_time: System.system_time()},
      %{pipeline_id: state.id, domain: state.domain}
    )
  end

  @spec emit_pipeline_stop(State.t()) :: :ok
  defp emit_pipeline_stop(state) do
    :telemetry.execute(
      [:prismatic_convergence, :pipeline, :stop],
      %{
        duration: state.total_duration_ms || 0,
        error_count: map_size(state.errors)
      },
      %{
        pipeline_id: state.id,
        domain: state.domain,
        status: state.status
      }
    )
  end

  @spec emit_stage_start(stage(), State.t()) :: :ok
  defp emit_stage_start(stage, state) do
    :telemetry.execute(
      [:prismatic_convergence, :pipeline, :stage, :start],
      %{system_time: System.system_time()},
      %{pipeline_id: state.id, domain: state.domain, stage: stage}
    )
  end

  @spec emit_stage_stop(stage(), State.t(), non_neg_integer()) :: :ok
  defp emit_stage_stop(stage, state, duration_ms) do
    :telemetry.execute(
      [:prismatic_convergence, :pipeline, :stage, :stop],
      %{duration: duration_ms},
      %{
        pipeline_id: state.id,
        domain: state.domain,
        stage: stage,
        has_errors: Map.has_key?(state.errors, stage)
      }
    )
  end

end
