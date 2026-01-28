defmodule Prismatic.Evolution.PlatformEvolution do
  @moduledoc """
  Unified Platform Evolution Engine.

  Tracks fitness metrics, evolution state, and improvement opportunities
  across all core components: Algorithms, Logic, Blackboard, Bifurcation, OSINT.

  Implements evolutionary algorithms for autonomous platform improvement:
  - Fitness assessment per component
  - Cross-component integration health
  - Mycelial network topology monitoring
  - Automated improvement recommendations

  ## Architecture

  ```
  PlatformEvolution (GenServer)
       |
       +-- Fitness Assessment Engine
       |     +-- Per-component scoring (5 dimensions)
       |     +-- Cross-component integration checks
       |     +-- Weighted aggregation
       |
       +-- Evolution Cycle Driver
       |     +-- Generation tracking
       |     +-- Improvement recording
       |     +-- History analysis
       |
       +-- Mycelial Health Monitor
       |     +-- Hub connectivity
       |     +-- Signal propagation tracking
       |     +-- Topology awareness
       |
       +-- Recommendation Engine
             +-- Gap analysis
             +-- Priority ranking
             +-- Integration suggestions
  ```

  ## Usage

      # Start the evolution tracker
      {:ok, pid} = PlatformEvolution.start_link()

      # Assess individual component fitness
      {:ok, score} = PlatformEvolution.assess_fitness(:algorithms)

      # Full platform fitness
      {:ok, platform_score} = PlatformEvolution.assess_platform_fitness()

      # Trigger evolution cycle
      {:ok, result} = PlatformEvolution.evolve_platform()

      # Get improvement recommendations
      {:ok, recs} = PlatformEvolution.get_recommendations()

      # Generation report
      {:ok, report} = PlatformEvolution.generation_report()
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  @components [:algorithms, :logic, :blackboard, :bifurcation, :osint]

  @component_apps %{
    algorithms: :prismatic_algorithms,
    logic: :prismatic_logic_prolog,
    blackboard: :prismatic_blackboard,
    bifurcation: :prismatic_bifurcation,
    osint: :prismatic_osint_core
  }

  @fitness_weights %{
    test_coverage: 0.25,
    doc_coverage: 0.15,
    integration_score: 0.20,
    mycelial_score: 0.15,
    performance_score: 0.25
  }

  @type fitness_score :: %{
          test_coverage: float(),
          doc_coverage: float(),
          integration_score: float(),
          mycelial_score: float(),
          performance_score: float(),
          overall: float()
        }

  @type component :: :algorithms | :logic | :blackboard | :bifurcation | :osint

  @type improvement :: %{
          component: component(),
          description: String.t(),
          category: atom(),
          impact: float(),
          recorded_at: DateTime.t()
        }

  @type recommendation :: %{
          priority: :critical | :high | :medium | :low,
          component: component() | :platform,
          category: atom(),
          description: String.t(),
          action: String.t(),
          estimated_impact: float()
        }

  @type state :: %{
          generation: non_neg_integer(),
          fitness_scores: %{optional(component()) => fitness_score()},
          component_health: %{optional(component()) => :healthy | :degraded | :unavailable},
          mycelial_topology: map(),
          evolution_history: [map()],
          improvement_queue: [improvement()],
          last_evolved_at: DateTime.t() | nil,
          started_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the PlatformEvolution GenServer.

  ## Options

    * `:name` - Process name (default: `#{__MODULE__}`)
    * `:auto_assess` - Run initial assessment on start (default: false)

  ## Examples

      {:ok, pid} = PlatformEvolution.start_link()
      {:ok, pid} = PlatformEvolution.start_link(name: :my_evolution)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Assess fitness of a single component.

  Evaluates test coverage, documentation, integration health,
  mycelial connectivity, and performance for the given component.

  ## Parameters

    * `component` - One of #{inspect(@components)}

  ## Returns

    * `{:ok, fitness_score()}` - Component fitness assessment
    * `{:error, :unknown_component}` - Invalid component name

  ## Examples

      {:ok, score} = PlatformEvolution.assess_fitness(:algorithms)
      # => {:ok, %{test_coverage: 0.85, doc_coverage: 0.90, ..., overall: 0.87}}
  """
  @spec assess_fitness(component()) :: {:ok, fitness_score()} | {:error, term()}
  def assess_fitness(component) when component in @components do
    GenServer.call(__MODULE__, {:assess_fitness, component}, 30_000)
  end

  def assess_fitness(_component), do: {:error, :unknown_component}

  @doc """
  Assess overall platform fitness across all components.

  Returns per-component scores and an aggregated platform score.

  ## Returns

    * `{:ok, map()}` - Platform-wide fitness assessment

  ## Examples

      {:ok, result} = PlatformEvolution.assess_platform_fitness()
      # => {:ok, %{
      #   components: %{algorithms: %{...}, logic: %{...}, ...},
      #   platform_overall: 0.88,
      #   weakest_component: :logic,
      #   strongest_component: :algorithms
      # }}
  """
  @spec assess_platform_fitness() :: {:ok, map()}
  def assess_platform_fitness do
    GenServer.call(__MODULE__, :assess_platform_fitness, 60_000)
  end

  @doc """
  Trigger evolution for a single component.

  Assesses current fitness, identifies improvement opportunities,
  and records the evolution attempt.

  ## Parameters

    * `component` - Component to evolve

  ## Returns

    * `{:ok, map()}` - Evolution result with recommendations
    * `{:error, term()}` - Evolution failed
  """
  @spec evolve_component(component()) :: {:ok, map()} | {:error, term()}
  def evolve_component(component) when component in @components do
    GenServer.call(__MODULE__, {:evolve_component, component}, 30_000)
  end

  def evolve_component(_component), do: {:error, :unknown_component}

  @doc """
  Run a full platform evolution cycle.

  Assesses all components, identifies the weakest areas,
  generates improvement recommendations, and increments
  the generation counter.

  ## Returns

    * `{:ok, map()}` - Full evolution cycle result
  """
  @spec evolve_platform() :: {:ok, map()}
  def evolve_platform do
    GenServer.call(__MODULE__, :evolve_platform, 120_000)
  end

  @doc """
  Get current improvement recommendations.

  Returns prioritized list of improvements sorted by estimated impact.

  ## Returns

    * `{:ok, [recommendation()]}` - Ordered list of recommendations
  """
  @spec get_recommendations() :: {:ok, [recommendation()]}
  def get_recommendations do
    GenServer.call(__MODULE__, :get_recommendations, 10_000)
  end

  @doc """
  Get the full evolution history.

  Returns list of all evolution cycles with their results.

  ## Returns

    * `{:ok, [map()]}` - Evolution history entries
  """
  @spec get_evolution_history() :: {:ok, [map()]}
  def get_evolution_history do
    GenServer.call(__MODULE__, :get_evolution_history, 10_000)
  end

  @doc """
  Get mycelial network health status.

  Checks connectivity to the MycelialHub, registered domains,
  and signal propagation health.

  ## Returns

    * `{:ok, map()}` - Mycelial network health report
  """
  @spec get_mycelial_health() :: {:ok, map()}
  def get_mycelial_health do
    GenServer.call(__MODULE__, :get_mycelial_health, 10_000)
  end

  @doc """
  Record an improvement made to a component.

  ## Parameters

    * `component` - Component that was improved
    * `improvement` - Map describing the improvement

  ## Returns

    * `{:ok, improvement()}` - Recorded improvement

  ## Examples

      {:ok, imp} = PlatformEvolution.record_improvement(:algorithms, %{
        description: "Added wavelet transform optimization",
        category: :performance,
        impact: 0.15
      })
  """
  @spec record_improvement(component(), map()) :: {:ok, improvement()} | {:error, term()}
  def record_improvement(component, improvement) when component in @components do
    GenServer.call(__MODULE__, {:record_improvement, component, improvement}, 10_000)
  end

  def record_improvement(_component, _improvement), do: {:error, :unknown_component}

  @doc """
  Generate a comprehensive generation report.

  Includes current generation, all component scores, evolution history,
  and strategic recommendations.

  ## Returns

    * `{:ok, map()}` - Comprehensive generation report
  """
  @spec generation_report() :: {:ok, map()}
  def generation_report do
    GenServer.call(__MODULE__, :generation_report, 30_000)
  end

  @doc """
  Get the list of tracked components.

  ## Returns

    * List of component atoms
  """
  @spec components() :: [component()]
  def components, do: @components

  @doc """
  Get the fitness dimension weights used for scoring.

  ## Returns

    * Map of dimension to weight
  """
  @spec fitness_weights() :: map()
  def fitness_weights, do: @fitness_weights

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      generation: 0,
      fitness_scores: %{},
      component_health: %{},
      mycelial_topology: %{},
      evolution_history: [],
      improvement_queue: [],
      last_evolved_at: nil,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    if Keyword.get(opts, :auto_assess, false) do
      send(self(), :initial_assessment)
    end

    Logger.info("[PlatformEvolution] Started (v#{@vsn})")
    {:ok, state}
  end

  @impl true
  def handle_call({:assess_fitness, component}, _from, state) do
    score = compute_component_fitness(component)
    new_state = put_in(state, [:fitness_scores, component], score)
    health = determine_component_health(score)
    new_state = put_in(new_state, [:component_health, component], health)
    {:reply, {:ok, score}, new_state}
  end

  @impl true
  def handle_call(:assess_platform_fitness, _from, state) do
    {component_scores, new_state} = assess_all_components(state)
    platform_result = build_platform_assessment(component_scores)
    {:reply, {:ok, platform_result}, new_state}
  end

  @impl true
  def handle_call({:evolve_component, component}, _from, state) do
    score = compute_component_fitness(component)
    recommendations = generate_component_recommendations(component, score)

    result = %{
      component: component,
      fitness_before: Map.get(state.fitness_scores, component),
      fitness_current: score,
      recommendations: recommendations,
      evolved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_state =
      state
      |> put_in([:fitness_scores, component], score)
      |> put_in([:component_health, component], determine_component_health(score))

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:evolve_platform, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Assess all components
    {component_scores, assessed_state} = assess_all_components(state)

    # Build platform assessment
    platform_assessment = build_platform_assessment(component_scores)

    # Generate recommendations
    recommendations = generate_platform_recommendations(component_scores)

    # Build evolution entry
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = System.monotonic_time(:millisecond) - start_time

    evolution_entry = %{
      generation: assessed_state.generation + 1,
      fitness_scores: component_scores,
      platform_overall: platform_assessment.platform_overall,
      weakest_component: platform_assessment.weakest_component,
      recommendations_count: length(recommendations),
      duration_ms: duration_ms,
      evolved_at: now
    }

    new_state =
      assessed_state
      |> Map.put(:generation, assessed_state.generation + 1)
      |> Map.put(:last_evolved_at, now)
      |> Map.update!(:evolution_history, fn history ->
        [evolution_entry | history] |> Enum.take(100)
      end)

    result = %{
      generation: new_state.generation,
      platform_assessment: platform_assessment,
      recommendations: recommendations,
      evolution_entry: evolution_entry,
      duration_ms: duration_ms
    }

    emit_evolution_telemetry(result)

    Logger.info(
      "[PlatformEvolution] Evolution cycle #{new_state.generation} complete " <>
        "(fitness: #{Float.round(platform_assessment.platform_overall, 3)}, " <>
        "duration: #{duration_ms}ms)"
    )

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call(:get_recommendations, _from, state) do
    recommendations = generate_platform_recommendations(state.fitness_scores)
    {:reply, {:ok, recommendations}, state}
  end

  @impl true
  def handle_call(:get_evolution_history, _from, state) do
    {:reply, {:ok, state.evolution_history}, state}
  end

  @impl true
  def handle_call(:get_mycelial_health, _from, state) do
    health = compute_mycelial_health()
    new_state = Map.put(state, :mycelial_topology, health)
    {:reply, {:ok, health}, new_state}
  end

  @impl true
  def handle_call({:record_improvement, component, improvement_data}, _from, state) do
    improvement = %{
      component: component,
      description: Map.get(improvement_data, :description, ""),
      category: Map.get(improvement_data, :category, :general),
      impact: Map.get(improvement_data, :impact, 0.0),
      recorded_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_state =
      Map.update!(state, :improvement_queue, fn queue ->
        [improvement | queue] |> Enum.take(500)
      end)

    Logger.info(
      "[PlatformEvolution] Recorded improvement for #{component}: #{improvement.description}"
    )

    {:reply, {:ok, improvement}, new_state}
  end

  @impl true
  def handle_call(:generation_report, _from, state) do
    {component_scores, new_state} = assess_all_components(state)
    platform_assessment = build_platform_assessment(component_scores)
    recommendations = generate_platform_recommendations(component_scores)
    mycelial_health = compute_mycelial_health()

    report = %{
      generation: new_state.generation,
      started_at: new_state.started_at,
      last_evolved_at: new_state.last_evolved_at,
      component_scores: component_scores,
      component_health: new_state.component_health,
      platform_assessment: platform_assessment,
      mycelial_health: mycelial_health,
      recommendations: recommendations,
      evolution_history_count: length(new_state.evolution_history),
      recent_history: Enum.take(new_state.evolution_history, 5),
      improvements_recorded: length(new_state.improvement_queue),
      recent_improvements: Enum.take(new_state.improvement_queue, 10),
      report_generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, {:ok, report}, new_state}
  end

  @impl true
  def handle_info(:initial_assessment, state) do
    {_scores, new_state} = assess_all_components(state)
    {:noreply, new_state}
  end

  # ============================================================================
  # Fitness Computation
  # ============================================================================

  @spec compute_component_fitness(component()) :: fitness_score()
  defp compute_component_fitness(component) do
    app = Map.get(@component_apps, component)

    test_coverage = measure_test_coverage(app)
    doc_coverage = measure_doc_coverage(app)
    integration_score = measure_integration(component)
    mycelial_score = measure_mycelial_connectivity(component)
    performance_score = measure_performance(component)

    overall =
      test_coverage * @fitness_weights.test_coverage +
        doc_coverage * @fitness_weights.doc_coverage +
        integration_score * @fitness_weights.integration_score +
        mycelial_score * @fitness_weights.mycelial_score +
        performance_score * @fitness_weights.performance_score

    %{
      test_coverage: Float.round(test_coverage, 4),
      doc_coverage: Float.round(doc_coverage, 4),
      integration_score: Float.round(integration_score, 4),
      mycelial_score: Float.round(mycelial_score, 4),
      performance_score: Float.round(performance_score, 4),
      overall: Float.round(overall, 4)
    }
  end

  @spec measure_test_coverage(atom()) :: float()
  defp measure_test_coverage(app) do
    app_path = "apps/#{app}"

    if File.dir?(app_path) do
      source_count = count_files(app_path, "lib", "*.ex")
      test_count = count_files(app_path, "test", "*_test.exs")

      if source_count > 0 do
        # Ratio of test files to source files, capped at 1.0
        min(1.0, test_count / max(1, source_count))
      else
        0.0
      end
    else
      0.0
    end
  end

  @spec measure_doc_coverage(atom()) :: float()
  defp measure_doc_coverage(app) do
    app_path = "apps/#{app}/lib"

    if File.dir?(app_path) do
      {modules_with_doc, total_modules} = scan_doc_coverage(app_path)

      if total_modules > 0 do
        min(1.0, modules_with_doc / total_modules)
      else
        0.0
      end
    else
      0.0
    end
  end

  @spec measure_integration(component()) :: float()
  defp measure_integration(component) do
    # Check for cross-component integration indicators:
    # - Adapter implementations
    # - Cross-component test files
    # - Protocol implementations
    app = Map.get(@component_apps, component)
    app_path = "apps/#{app}"

    if File.dir?(app_path) do
      scores = []

      # Check for adapter/integration modules
      integration_count = count_files(app_path, "lib", "*integration*.ex")
      adapter_count = count_files(app_path, "lib", "*adapter*.ex")
      bridge_count = count_files(app_path, "lib", "*bridge*.ex")

      has_integration = integration_count + adapter_count + bridge_count > 0
      scores = [if(has_integration, do: 1.0, else: 0.3) | scores]

      # Check for cross-component tests
      integration_test_count = count_files(app_path, "test", "*integration*_test.exs")
      scores = [if(integration_test_count > 0, do: 1.0, else: 0.4) | scores]

      # Check for mix.exs dependencies on other core apps
      dep_score = check_cross_dependencies(app, component)
      scores = [dep_score | scores]

      if Enum.empty?(scores), do: 0.5, else: Enum.sum(scores) / length(scores)
    else
      0.0
    end
  end

  @spec measure_mycelial_connectivity(component()) :: float()
  defp measure_mycelial_connectivity(component) do
    app = Map.get(@component_apps, component)
    app_path = "apps/#{app}/lib"

    if File.dir?(app_path) do
      # Check for mycelial integration points
      mycelial_count = count_files(app_path, ".", "*mycelial*.ex")
      propagation_count = count_files(app_path, ".", "*propagat*.ex")
      signal_count = count_files(app_path, ".", "*signal*.ex")

      connectivity_indicators = mycelial_count + propagation_count + signal_count

      cond do
        connectivity_indicators >= 3 -> 1.0
        connectivity_indicators == 2 -> 0.8
        connectivity_indicators == 1 -> 0.6
        true -> 0.3
      end
    else
      0.0
    end
  end

  @spec measure_performance(component()) :: float()
  defp measure_performance(component) do
    app = Map.get(@component_apps, component)
    app_path = "apps/#{app}"

    if File.dir?(app_path) do
      scores = []

      # Check for benchmark files
      bench_count = count_files(app_path, ".", "*bench*.exs") +
        count_files(app_path, ".", "*benchmark*.exs")
      scores = [if(bench_count > 0, do: 1.0, else: 0.4) | scores]

      # Check for performance-related modules
      perf_count = count_files(app_path, "lib", "*performance*.ex") +
        count_files(app_path, "lib", "*optim*.ex")
      scores = [if(perf_count > 0, do: 1.0, else: 0.5) | scores]

      # Check for telemetry integration
      telemetry_count = count_files(app_path, "lib", "*telemetry*.ex")
      scores = [if(telemetry_count > 0, do: 1.0, else: 0.3) | scores]

      if Enum.empty?(scores), do: 0.5, else: Enum.sum(scores) / length(scores)
    else
      0.0
    end
  end

  # ============================================================================
  # Assessment Helpers
  # ============================================================================

  @spec assess_all_components(state()) :: {%{optional(component()) => fitness_score()}, state()}
  defp assess_all_components(state) do
    component_scores =
      @components
      |> Enum.map(fn comp -> {comp, compute_component_fitness(comp)} end)
      |> Enum.into(%{})

    component_health =
      component_scores
      |> Enum.map(fn {comp, score} -> {comp, determine_component_health(score)} end)
      |> Enum.into(%{})

    new_state =
      state
      |> Map.put(:fitness_scores, component_scores)
      |> Map.put(:component_health, component_health)

    {component_scores, new_state}
  end

  @spec build_platform_assessment(%{optional(component()) => fitness_score()}) :: map()
  defp build_platform_assessment(component_scores) do
    if map_size(component_scores) == 0 do
      %{
        components: %{},
        platform_overall: 0.0,
        weakest_component: nil,
        strongest_component: nil,
        component_count: 0
      }
    else
      overalls =
        Enum.map(component_scores, fn {comp, score} -> {comp, score.overall} end)

      {weakest, weakest_score} = Enum.min_by(overalls, fn {_c, o} -> o end)
      {strongest, strongest_score} = Enum.max_by(overalls, fn {_c, o} -> o end)
      platform_overall = Enum.sum(Enum.map(overalls, fn {_c, o} -> o end)) / length(overalls)

      %{
        components: component_scores,
        platform_overall: Float.round(platform_overall, 4),
        weakest_component: weakest,
        weakest_score: Float.round(weakest_score, 4),
        strongest_component: strongest,
        strongest_score: Float.round(strongest_score, 4),
        component_count: map_size(component_scores),
        fitness_spread: Float.round(strongest_score - weakest_score, 4)
      }
    end
  end

  @spec determine_component_health(fitness_score()) :: :healthy | :degraded | :unavailable
  defp determine_component_health(%{overall: overall}) do
    cond do
      overall >= 0.7 -> :healthy
      overall >= 0.4 -> :degraded
      true -> :unavailable
    end
  end

  # ============================================================================
  # Recommendation Engine
  # ============================================================================

  @spec generate_component_recommendations(component(), fitness_score()) :: [recommendation()]
  defp generate_component_recommendations(component, score) do
    recommendations = []

    recommendations =
      if score.test_coverage < 0.6 do
        [
          %{
            priority: priority_for_score(score.test_coverage),
            component: component,
            category: :testing,
            description:
              "Low test coverage (#{format_pct(score.test_coverage)}) for #{component}",
            action: "Add tests for #{component} modules, target 80%+ file coverage ratio",
            estimated_impact: (0.8 - score.test_coverage) * @fitness_weights.test_coverage
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if score.doc_coverage < 0.6 do
        [
          %{
            priority: priority_for_score(score.doc_coverage),
            component: component,
            category: :documentation,
            description:
              "Documentation gaps (#{format_pct(score.doc_coverage)}) in #{component}",
            action: "Add @moduledoc to undocumented modules in #{component}",
            estimated_impact: (0.8 - score.doc_coverage) * @fitness_weights.doc_coverage
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if score.integration_score < 0.5 do
        [
          %{
            priority: :medium,
            component: component,
            category: :integration,
            description: "Limited cross-component integration for #{component}",
            action:
              "Add integration modules or cross-component tests connecting #{component} to other core components",
            estimated_impact: (0.7 - score.integration_score) * @fitness_weights.integration_score
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if score.mycelial_score < 0.5 do
        [
          %{
            priority: :low,
            component: component,
            category: :mycelial,
            description:
              "Weak mycelial connectivity (#{format_pct(score.mycelial_score)}) for #{component}",
            action:
              "Add mycelial integration module to #{component} for signal propagation",
            estimated_impact: (0.7 - score.mycelial_score) * @fitness_weights.mycelial_score
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if score.performance_score < 0.5 do
        [
          %{
            priority: :medium,
            component: component,
            category: :performance,
            description:
              "Missing performance infrastructure for #{component}",
            action:
              "Add benchmarks and telemetry to #{component}",
            estimated_impact:
              (0.7 - score.performance_score) * @fitness_weights.performance_score
          }
          | recommendations
        ]
      else
        recommendations
      end

    Enum.sort_by(recommendations, fn r -> priority_order(r.priority) end)
  end

  @spec generate_platform_recommendations(%{optional(component()) => fitness_score()}) ::
          [recommendation()]
  defp generate_platform_recommendations(component_scores) when map_size(component_scores) == 0 do
    [
      %{
        priority: :critical,
        component: :platform,
        category: :assessment,
        description: "No component fitness data available",
        action: "Run evolve_platform/0 to establish baseline fitness scores",
        estimated_impact: 1.0
      }
    ]
  end

  defp generate_platform_recommendations(component_scores) do
    # Per-component recommendations
    component_recs =
      component_scores
      |> Enum.flat_map(fn {comp, score} ->
        generate_component_recommendations(comp, score)
      end)

    # Platform-wide recommendations
    platform_recs = generate_cross_cutting_recommendations(component_scores)

    (component_recs ++ platform_recs)
    |> Enum.sort_by(fn r -> priority_order(r.priority) end)
    |> Enum.take(20)
  end

  @spec generate_cross_cutting_recommendations(%{optional(component()) => fitness_score()}) ::
          [recommendation()]
  defp generate_cross_cutting_recommendations(component_scores) do
    recs = []

    # Check fitness spread
    overalls = Enum.map(component_scores, fn {_c, s} -> s.overall end)
    spread = Enum.max(overalls) - Enum.min(overalls)

    recs =
      if spread > 0.3 do
        {weakest, _} =
          Enum.min_by(component_scores, fn {_c, s} -> s.overall end)

        [
          %{
            priority: :high,
            component: :platform,
            category: :balance,
            description:
              "Large fitness spread (#{format_pct(spread)}) across components. " <>
                "#{weakest} is significantly behind",
            action: "Focus improvement efforts on #{weakest} to reduce platform imbalance",
            estimated_impact: spread * 0.3
          }
          | recs
        ]
      else
        recs
      end

    # Check average mycelial connectivity
    avg_mycelial =
      component_scores
      |> Enum.map(fn {_c, s} -> s.mycelial_score end)
      |> then(fn scores -> Enum.sum(scores) / max(1, length(scores)) end)

    recs =
      if avg_mycelial < 0.5 do
        [
          %{
            priority: :medium,
            component: :platform,
            category: :mycelial,
            description:
              "Platform-wide mycelial connectivity is low (#{format_pct(avg_mycelial)})",
            action:
              "Implement mycelial bridges between components for cross-domain signal propagation",
            estimated_impact: (0.7 - avg_mycelial) * 0.15
          }
          | recs
        ]
      else
        recs
      end

    # Check average integration
    avg_integration =
      component_scores
      |> Enum.map(fn {_c, s} -> s.integration_score end)
      |> then(fn scores -> Enum.sum(scores) / max(1, length(scores)) end)

    recs =
      if avg_integration < 0.5 do
        [
          %{
            priority: :high,
            component: :platform,
            category: :integration,
            description:
              "Cross-component integration is weak (#{format_pct(avg_integration)})",
            action:
              "Add integration tests and adapter modules between core components",
            estimated_impact: (0.7 - avg_integration) * 0.2
          }
          | recs
        ]
      else
        recs
      end

    recs
  end

  # ============================================================================
  # Mycelial Health
  # ============================================================================

  @spec compute_mycelial_health() :: map()
  defp compute_mycelial_health do
    hub_status = check_mycelial_hub()

    per_component =
      @components
      |> Enum.map(fn comp ->
        {comp, measure_mycelial_connectivity(comp)}
      end)
      |> Enum.into(%{})

    avg_connectivity =
      per_component
      |> Map.values()
      |> then(fn scores -> Enum.sum(scores) / max(1, length(scores)) end)

    %{
      hub_status: hub_status,
      per_component_connectivity: per_component,
      average_connectivity: Float.round(avg_connectivity, 4),
      overall_health: determine_mycelial_overall(hub_status, avg_connectivity),
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec check_mycelial_hub() :: :running | :stopped
  defp check_mycelial_hub do
    if function_exported?(Prismatic.MycelialHub, :running?, 0) do
      try do
        if Prismatic.MycelialHub.running?(), do: :running, else: :stopped
      rescue
        _ -> :stopped
      end
    else
      :stopped
    end
  end

  @spec determine_mycelial_overall(:running | :stopped, float()) ::
          :healthy | :degraded | :disconnected
  defp determine_mycelial_overall(:running, avg) when avg >= 0.6, do: :healthy
  defp determine_mycelial_overall(:running, _avg), do: :degraded
  defp determine_mycelial_overall(:stopped, _avg), do: :disconnected

  # ============================================================================
  # File System Scanning Helpers
  # ============================================================================

  @spec count_files(String.t(), String.t(), String.t()) :: non_neg_integer()
  defp count_files(base_path, sub_dir, pattern) do
    search_path =
      if sub_dir == "." do
        Path.join(base_path, "**")
      else
        Path.join([base_path, sub_dir, "**"])
      end

    full_pattern = Path.join(search_path, pattern)

    full_pattern
    |> Path.wildcard()
    |> length()
  end

  @spec scan_doc_coverage(String.t()) :: {non_neg_integer(), non_neg_integer()}
  defp scan_doc_coverage(lib_path) do
    ex_files =
      Path.join([lib_path, "**", "*.ex"])
      |> Path.wildcard()

    total = length(ex_files)

    with_doc =
      ex_files
      |> Enum.count(fn file ->
        case File.read(file) do
          {:ok, content} -> String.contains?(content, "@moduledoc")
          _ -> false
        end
      end)

    {with_doc, total}
  end

  @spec check_cross_dependencies(atom(), component()) :: float()
  defp check_cross_dependencies(app, _component) do
    mix_path = "apps/#{app}/mix.exs"

    case File.read(mix_path) do
      {:ok, content} ->
        other_core_apps =
          @component_apps
          |> Map.values()
          |> Enum.reject(&(&1 == app))

        dep_count =
          Enum.count(other_core_apps, fn dep_app ->
            String.contains?(content, ":#{dep_app}")
          end)

        cond do
          dep_count >= 2 -> 1.0
          dep_count == 1 -> 0.7
          true -> 0.3
        end

      {:error, _} ->
        0.0
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_evolution_telemetry(map()) :: :ok
  defp emit_evolution_telemetry(result) do
    :telemetry.execute(
      [:prismatic, :platform_evolution, :cycle_completed],
      %{
        generation: result.generation,
        platform_overall: result.platform_assessment.platform_overall,
        duration_ms: result.duration_ms,
        recommendations_count: length(result.recommendations)
      },
      %{
        weakest_component: result.platform_assessment.weakest_component,
        strongest_component: result.platform_assessment.strongest_component
      }
    )

    :ok
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @spec priority_for_score(float()) :: :critical | :high | :medium | :low
  defp priority_for_score(score) when score < 0.3, do: :critical
  defp priority_for_score(score) when score < 0.5, do: :high
  defp priority_for_score(score) when score < 0.7, do: :medium
  defp priority_for_score(_score), do: :low

  @spec priority_order(:critical | :high | :medium | :low) :: non_neg_integer()
  defp priority_order(:critical), do: 0
  defp priority_order(:high), do: 1
  defp priority_order(:medium), do: 2
  defp priority_order(:low), do: 3

  @spec format_pct(float()) :: String.t()
  defp format_pct(value) when is_float(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp format_pct(_), do: "N/A"
end
