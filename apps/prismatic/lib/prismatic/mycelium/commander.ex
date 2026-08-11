# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mycelium commander — intentional randomization for distributed resilience and jitter.
defmodule Prismatic.Mycelium.Commander do
  @moduledoc """
  Central command module for mycelial network operations.

  The Commander provides a unified interface for all mycelial network operations
  including pattern propagation, emergence detection, network healing, and
  evolutionary improvements across the Prismatic ecosystem.

  ## Features

  - **Pattern Propagation**: High-throughput pattern distribution (500K/sec)
  - **Emergence Detection**: Collective behavior pattern recognition
  - **Network Healing**: Self-repair and optimization mechanisms
  - **Evolutionary Improvements**: Generation-based pattern evolution
  - **Cross-Domain Coordination**: Seamless multi-domain integration

  ## Architecture

      +---------------------------------------------------------+
      |               Mycelium Commander                         |
      |                                                         |
      |   /propagate   /analyze   /connect   /heal   /evolve   |
      |        |           |          |         |        |      |
      |   +----v-----------v----------v---------v--------v----+ |
      |   |           Coordinator (GenServer)                 | |
      |   +------------------+--------------------------------+ |
      |                      |                                  |
      |   +------------------v--------------------------------+ |
      |   |     PatternStreamingPropagator (500K/sec)        | |
      |   +---------------------------------------------------+ |
      |                                                         |
      |   +---------------------------------------------------+ |
      |   |     EventStreamingAdapter (GenStage Pipeline)     | |
      |   +---------------------------------------------------+ |
      +---------------------------------------------------------+

  ## Usage

      # Propagate patterns across domains
      {:ok, result} = Commander.propagate(:platform)

      # Analyze emergence patterns
      {:ok, patterns} = Commander.analyze(discover_emergence: true)

      # Connect domains
      :ok = Commander.connect_domains([:osint, :nabla])

      # Heal network issues
      {:ok, result} = Commander.heal_network()

      # Trigger evolution
      {:ok, result} = Commander.evolve(generation: 2)

      # Get network health
      {:ok, health} = Commander.get_network_health()

  """

  use GenServer

  alias Prismatic.Mycelium.Coordinator
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Mycelium.Propagator
  alias Prismatic.Mycelium.RealSources
  alias Prismatic.Mycelium.Topology

  require Logger

  @type propagation_opts :: [
          bidirectional: boolean(),
          async: boolean(),
          dry_run: boolean(),
          target_domains: [atom()]
        ]

  @type analysis_opts :: [
          discover_emergence: boolean(),
          detailed: boolean()
        ]

  @type healing_opts :: [
          target: String.t(),
          dry_run: boolean(),
          detailed: boolean()
        ]

  @type evolution_opts :: [
          generation: pos_integer(),
          scope: atom() | [atom()],
          dry_run: boolean()
        ]

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  @compatibility_matrix %{
    osint: [:nabla, :catch, :societies],
    nabla: [:osint, :catch, :societies],
    catch: [:osint, :nabla, :societies],
    societies: [:osint, :nabla, :catch, :storage, :web, :agents],
    storage: [:web, :agents, :societies],
    web: [:storage, :agents, :societies],
    agents: [:osint, :nabla, :catch, :societies, :storage, :web]
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Mycelium Commander GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Propagates successful patterns across the ecosystem.

  ## Parameters

  - `scope` - Scope of propagation (:platform, domain atom, or list of domains)
  - `opts` - Propagation options

  ## Options

  - `:bidirectional` - Enable bidirectional pattern flow (default: false)
  - `:async` - Use async event streaming (default: true)
  - `:dry_run` - Preview without executing (default: false)
  - `:target_domains` - Specific target domains

  ## Examples

      {:ok, result} = Commander.propagate(:platform)
      {:ok, result} = Commander.propagate(:osint, bidirectional: true)
      {:ok, result} = Commander.propagate([:osint, :nabla], async: true)

  """
  @spec propagate(atom() | [atom()], propagation_opts()) :: {:ok, map()} | {:error, term()}
  def propagate(scope, opts \\ []) do
    # Use 10-minute timeout for mycelial propagation (network-wide coordination)
    GenServer.call(__MODULE__, {:propagate, scope, opts}, 600_000)
  end

  @doc """
  Analyzes the mycelial network for patterns and emergent behaviors.

  ## Options

  - `:discover_emergence` - Activate emergence detection algorithms
  - `:detailed` - Include detailed topology information

  ## Examples

      {:ok, result} = Commander.analyze()
      {:ok, result} = Commander.analyze(discover_emergence: true, detailed: true)

  """
  @spec analyze(analysis_opts()) :: {:ok, map()} | {:error, term()}
  def analyze(opts \\ []) do
    # Use 15-minute timeout for mycelial network analysis
    GenServer.call(__MODULE__, {:analyze, opts}, 900_000)
  end

  @doc """
  Establishes mycelial connections between domains.

  ## Parameters

  - `domains` - List of domains to connect
  - `opts` - Connection options

  ## Options

  - `:bidirectional` - Create bidirectional connections

  ## Examples

      :ok = Commander.connect_domains([:osint, :nabla])
      {:ok, result} = Commander.connect_domains([:storage, :web], bidirectional: true)

  """
  @spec connect_domains([atom()], keyword()) :: :ok | {:ok, map()} | {:error, term()}
  def connect_domains(domains, opts \\ []) do
    # Use 5-minute timeout for domain connection establishment
    GenServer.call(__MODULE__, {:connect_domains, domains, opts}, 300_000)
  end

  @doc """
  Heals network issues and optimizes connections.

  ## Options

  - `:target` - Specific target to heal ("all", "broken-links", etc.)
  - `:dry_run` - Preview healing actions without executing
  - `:detailed` - Include detailed issue information

  ## Examples

      {:ok, result} = Commander.heal_network()
      {:ok, result} = Commander.heal_network(target: "broken-links", dry_run: true)

  """
  @spec heal_network(healing_opts()) :: {:ok, map()} | {:error, term()}
  def heal_network(opts \\ []) do
    # Use 20-minute timeout for network healing (comprehensive repair operations)
    GenServer.call(__MODULE__, {:heal_network, opts}, 1_200_000)
  end

  @doc """
  Triggers evolutionary improvements across pattern generations.

  ## Options

  - `:generation` - Target generation number (default: 1)
  - `:scope` - Scope of evolution
  - `:dry_run` - Preview evolution without executing

  ## Examples

      {:ok, result} = Commander.evolve()
      {:ok, result} = Commander.evolve(generation: 3, scope: :osint)

  """
  @spec evolve(evolution_opts()) :: {:ok, map()} | {:error, term()}
  def evolve(opts \\ []) do
    # Use 30-minute timeout for evolutionary operations (multi-generational processing)
    GenServer.call(__MODULE__, {:evolve, opts}, 1_800_000)
  end

  @doc """
  Returns comprehensive network health assessment.

  ## Examples

      {:ok, health} = Commander.get_network_health()

  """
  @spec get_network_health() :: {:ok, map()} | {:error, term()}
  def get_network_health do
    GenServer.call(__MODULE__, :get_network_health, 30_000)
  end

  @doc """
  Returns the current status of the Mycelium Commander.

  ## Examples

      {:ok, status} = Commander.status()

  ## Returns

  A map containing:
  - `:status` - Current operational status (:active, :inactive, :unavailable)
  - `:commander_id` - Unique identifier for this commander instance
  - `:uptime_seconds` - Seconds since commander started
  - `:metrics` - Current operational metrics

  """
  @spec status() :: {:ok, map()} | {:error, term()}
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
    # ZERO:BARE_RESCUE_OK - GenServer.call/3 only fails via exit/1 (dead
    # process/timeout/linked crash), never a raised :error; no typed clause
    # is evidence-based here (pre-existing design gap, tracked separately).
  rescue
    _ -> {:ok, %{status: :unavailable, message: "Commander not running"}}
  end

  @doc """
  Starts a cross-domain session for coordinated operations across multiple domains.

  ## Examples

      {:ok, session_id} = Commander.start_cross_domain_session()

  ## Returns

  A tuple with:
  - `{:ok, session_id}` - Session ID for cross-domain coordination
  - `{:error, reason}` - Error if session could not be started

  """
  @spec start_cross_domain_session() :: {:ok, String.t()} | {:error, term()}
  def start_cross_domain_session do
    GenServer.call(__MODULE__, :start_cross_domain_session, 10_000)
    # ZERO:BARE_RESCUE_OK - same as status/0 above: GenServer.call/3 fails via
    # exit/1, not a raised :error, so no typed clause here is evidence-based.
  rescue
    _ -> {:error, :commander_not_available}
  end

  @doc """
  Returns compatible target domains for a given source domain.
  """
  @spec compatible_domains(atom()) :: [atom()]
  def compatible_domains(source) when is_atom(source) do
    Map.get(@compatibility_matrix, source, [])
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    commander_id = "commander-#{:rand.uniform(100_000)}"

    state = %{
      commander_id: commander_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts,
      propagation_history: [],
      evolution_generation: 0,
      # Mean pattern confidence measured by the previous evolve/1 run. `nil` until
      # the first run, so generation 1 reports no improvement instead of inventing one.
      last_fitness: nil,
      network_connections: initialize_network_connections(),
      metrics: %{
        propagations: 0,
        analyses: 0,
        healings: 0,
        evolutions: 0,
        patterns_propagated: 0
      }
    }

    Logger.info("[MyceliumCommander] Started: #{commander_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:propagate, scope, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Argument resolution is guarded on its own, because it is the only part of
    # this handler whose failure mode is enumerable. `propagate/2` takes `scope`
    # and `opts` with no type guards; resolve_propagation_domains/2 has no
    # catch-all clause (only :platform, is_atom, is_list), so a non-atom/non-list
    # scope raises FunctionClauseError, as does Keyword.get/3 - which requires
    # is_list/1 - when `opts` is a map, string or any other non-list.
    #
    # The dry_run read belongs inside this guard, not above it: it was the one
    # line of argument handling left outside, so propagate(:platform, %{}) still
    # killed the singleton on a caller's typo.
    resolved =
      try do
        {source_domains, target_domains} = resolve_propagation_domains(scope, opts)
        {:ok, source_domains, target_domains, Keyword.get(opts, :dry_run, false)}
      rescue
        e in [FunctionClauseError] ->
          Logger.error("[MyceliumCommander] Invalid propagation arguments: #{inspect(e)}")
          {:error, e}
      end

    result =
      case resolved do
        {:error, _} = error ->
          error

        {:ok, source_domains, target_domains, dry_run} ->
          Logger.info(
            "[MyceliumCommander] Propagating patterns: #{inspect(source_domains)} -> #{inspect(target_domains)}"
          )

          # The propagation work needs its own guard: narrowing it to the
          # argument-error type would let anything raised deeper in
          # simulate_propagation/4 or execute_propagation/4 escape and kill the
          # GenServer, where callers previously got {:error, e}.
          #
          # Catch-all, like the four sibling handlers, plus a catch for exits.
          # An enumerated list was tried here and reverted: execute_propagation/4
          # reaches real_domain_patterns/1, build_pattern_flows/2 and the
          # external Propagator.propagate_patterns/3, so any custom defexception
          # from that call graph would escape the list and kill the singleton
          # rather than failing this one request.
          #
          # The exit clause is additive, not a substitute. Propagation reaches a
          # separate GenServer, whose call timeout or death arrives as an exit,
          # and `rescue` does not catch exits at all - so the siblings' bare
          # rescue alone would have missed the likeliest failure while looking
          # exhaustive. Same pairing as stream_patterns_best_effort/3 below.
          try do
            if dry_run do
              simulate_propagation(
                source_domains,
                target_domains,
                state.network_connections,
                opts
              )
            else
              execute_propagation(source_domains, target_domains, state.network_connections, opts)
            end

            # ZERO:BARE_RESCUE_OK - singleton GenServer callback boundary, see above.
          rescue
            e ->
              Logger.error("[MyceliumCommander] Propagation error: #{inspect(e)}")
              {:error, e}
          catch
            :exit, reason ->
              Logger.error("[MyceliumCommander] Propagation exited: #{inspect(reason)}")
              {:error, {:exit, reason}}
          end
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, propagation_result} ->
        # Enhance result with timing
        enhanced_result = Map.put(propagation_result, :duration_ms, duration_ms)

        # Update state metrics
        new_state =
          state
          |> update_in([:metrics, :propagations], &(&1 + 1))
          |> update_in(
            [:metrics, :patterns_propagated],
            &(&1 + Map.get(propagation_result, :patterns_discovered, 0))
          )
          |> update_in([:propagation_history], fn history ->
            [
              %{
                timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
                scope: scope,
                patterns: Map.get(propagation_result, :patterns_discovered, 0),
                duration_ms: duration_ms
              }
              | Enum.take(history, 99)
            ]
          end)

        {:reply, {:ok, enhanced_result}, new_state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:analyze, opts}, _from, state) do
    discover_emergence = Keyword.get(opts, :discover_emergence, false)
    detailed = Keyword.get(opts, :detailed, false)

    result =
      try do
        # Get emergent patterns from real sources (Coordinator, else meta-registry)
        emergent_patterns =
          if discover_emergence do
            real_emergent_patterns()
          else
            []
          end

        # Build topology from REAL connection-graph state (computed graph metrics,
        # no hardcoded/fabricated values)
        topology =
          if detailed do
            build_topology(state.network_connections)
          else
            %{}
          end

        {:ok,
         %{
           emergent_patterns: emergent_patterns,
           network_topology: topology,
           domains_analyzed: @domains,
           analysis_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

        # get_coordinator_patterns/0's `case` is exhaustive against
        # Coordinator.get_emergent_patterns/0's actual implementation
        # (always {:ok, patterns}, verified in coordinator.ex) and
        # calculate_total_connections/1 only ever receives the always-a-map
        # `state.network_connections`; no reachable :error-kind exception.
        # Deliberately still a catch-all. Commander is a globally-registered
        # singleton: an exception outside an enumerated list would not fail this
        # one request, it would kill the process and take every in-flight and
        # subsequent mycelium operation with it until the supervisor restarts it.
        # Narrowing was tried and reverted for exactly that reason. The error is
        # logged and returned, not swallowed.
        # ZERO:BARE_RESCUE_OK - singleton GenServer callback boundary, see above.
      rescue
        e ->
          Logger.error("[MyceliumCommander] Analysis error: #{inspect(e)}")
          {:error, e}
      end

    new_state = update_in(state, [:metrics, :analyses], &(&1 + 1))

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:connect_domains, domains, opts}, _from, state) do
    bidirectional = Keyword.get(opts, :bidirectional, false)

    result =
      try do
        # Validate domains
        valid_domains = Enum.filter(domains, &(&1 in @domains))

        if Enum.count(valid_domains) < 2 do
          {:error, :insufficient_domains}
        else
          # Create connections
          connections_created = create_domain_connections(valid_domains, bidirectional)

          new_connections =
            Enum.reduce(connections_created, state.network_connections, fn conn, acc ->
              Map.update(acc, conn.from, [conn.to], fn existing ->
                Enum.uniq([conn.to | existing])
              end)
            end)

          {:ok,
           %{
             domains: valid_domains,
             connections_created: length(connections_created),
             bidirectional: bidirectional
           }, new_connections}
        end

        # Evidence: `connect_domains/2` takes `domains` with no type guard;
        # Enum.filter/2 on a non-enumerable `domains` (e.g. a bare atom)
        # raises Protocol.UndefinedError (Enumerable not implemented).
      rescue
        e in [Protocol.UndefinedError] ->
          Logger.error("[MyceliumCommander] Connection error: #{inspect(e)}")
          {:error, e}
      end

    case result do
      {:ok, connection_result, new_connections} ->
        new_state = %{state | network_connections: new_connections}
        {:reply, {:ok, connection_result}, new_state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:heal_network, opts}, _from, state) do
    dry_run = Keyword.get(opts, :dry_run, false)
    target = Keyword.get(opts, :target, "all")

    result =
      try do
        # Detect network issues
        issues = detect_network_issues(state.network_connections, target)

        health_before = calculate_network_health(state.network_connections, issues)

        healed_issues =
          if dry_run do
            # Mark as would-be-healed
            Enum.map(issues, &Map.put(&1, :healed, false))
          else
            # Actually heal issues
            heal_issues(issues, state.network_connections)
          end

        healed_count = Enum.count(healed_issues, & &1.healed)

        health_after =
          if dry_run do
            health_before
          else
            remaining_issues = Enum.reject(healed_issues, & &1.healed)
            calculate_network_health(state.network_connections, remaining_issues)
          end

        {:ok,
         %{
           issues_detected: healed_issues,
           issues_healed: healed_count,
           health_before: health_before,
           health_after: health_after
         }}

        # detect_network_issues/2's `case target do ... _ -> ... end` has a
        # full wildcard fallback and its own callees currently only ever
        # return [] or a well-formed literal issue map; calculate_network_health/2
        # and calculate_total_connections/1 only ever see the always-a-map
        # `state.network_connections`; no reachable :error-kind exception.
        # Deliberately still a catch-all. Commander is a globally-registered
        # singleton: an exception outside an enumerated list would not fail this
        # one request, it would kill the process and take every in-flight and
        # subsequent mycelium operation with it until the supervisor restarts it.
        # Narrowing was tried and reverted for exactly that reason. The error is
        # logged and returned, not swallowed.
        # ZERO:BARE_RESCUE_OK - singleton GenServer callback boundary, see above.
      rescue
        e ->
          Logger.error("[MyceliumCommander] Healing error: #{inspect(e)}")
          {:error, e}
      end

    new_state = update_in(state, [:metrics, :healings], &(&1 + 1))

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:evolve, opts}, _from, state) do
    generation = Keyword.get(opts, :generation, state.evolution_generation + 1)
    dry_run = Keyword.get(opts, :dry_run, false)
    scope = Keyword.get(opts, :scope, :platform)

    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # execute_evolution/3 only reads state, so the dry run reports exactly the
        # numbers the real run would produce instead of hardcoded placeholders.
        evolution_result = execute_evolution(scope, generation, state)

        if dry_run do
          {:ok, Map.put(evolution_result, :dry_run, true)}
        else
          {:ok, evolution_result}
        end

        # execute_evolution/3 ignores `scope` entirely (`defp execute_evolution(_scope, ...)`)
        # and only calls detect_network_issues/2 + calculate_network_health/2,
        # both established (see heal_network above) to have no reachable
        # :error-kind exception against this module's current state shape.
        # Deliberately still a catch-all. Commander is a globally-registered
        # singleton: an exception outside an enumerated list would not fail this
        # one request, it would kill the process and take every in-flight and
        # subsequent mycelium operation with it until the supervisor restarts it.
        # Narrowing was tried and reverted for exactly that reason. The error is
        # logged and returned, not swallowed.
        # ZERO:BARE_RESCUE_OK - singleton GenServer callback boundary, see above.
      rescue
        e ->
          Logger.error("[MyceliumCommander] Evolution error: #{inspect(e)}")
          {:error, e}
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, evolution_result} ->
        enhanced_result = Map.put(evolution_result, :duration_ms, duration_ms)

        # The operation counter tracks attempts, including previews — consistent with
        # propagate/heal_network. But a dry run must not advance the generation or move
        # the fitness baseline the next real run measures its delta against; otherwise
        # repeated previews inflate the generation number with no evolution behind it.
        counted = update_in(state, [:metrics, :evolutions], &(&1 + 1))

        new_state =
          if dry_run do
            counted
          else
            # A run with no measurement must not erase the baseline the next
            # measured run compares against.
            baseline =
              case evolution_result.fitness do
                nil -> state.last_fitness
                measured -> measured
              end

            counted
            |> Map.put(:evolution_generation, generation)
            |> Map.put(:last_fitness, baseline)
          end

        {:reply, {:ok, enhanced_result}, new_state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status_result = %{
      status: :active,
      commander_id: state.commander_id,
      uptime_seconds:
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.diff(
          state.started_at,
          :second
        ),
      metrics: state.metrics,
      evolution_generation: state.evolution_generation,
      network_connections_count: calculate_total_connections(state.network_connections)
    }

    {:reply, {:ok, status_result}, state}
  end

  @impl true
  def handle_call(:start_cross_domain_session, _from, state) do
    session_id = "session-#{System.unique_integer([:positive])}-#{:rand.uniform(10_000)}"

    Logger.info("[MyceliumCommander] Started cross-domain session: #{session_id}")

    {:reply, {:ok, session_id}, state}
  end

  @impl true
  def handle_call(:get_network_health, _from, state) do
    health_result =
      try do
        # Get component health statuses
        component_health = %{
          mcp_servers: check_mcp_health(),
          blackboard_substrate: check_blackboard_health(),
          agent_organisms: check_agent_health(),
          signal_propagation: check_signal_health(),
          resource_flows: check_resource_health()
        }

        # Calculate overall health
        issues = detect_network_issues(state.network_connections, "all")
        overall_health = calculate_network_health(state.network_connections, issues)

        # Generate recommendations
        recommendations = generate_recommendations(component_health, issues)

        {:ok,
         %{
           overall_health: overall_health,
           component_health: component_health,
           healing_status: %{
             active_healings: 0,
             last_healing: "N/A"
           },
           recommendations: recommendations,
           metrics: state.metrics,
           uptime_seconds:
             DateTime.utc_now()
             |> DateTime.truncate(:second)
             |> DateTime.diff(
               state.started_at,
               :second
             )
         }}

        # check_*_health/0 helpers use Code.ensure_loaded?/1 and
        # Process.whereis/1 (never raise) or return literal atoms;
        # generate_recommendations/2 operates on a component_health map
        # literal built immediately above; detect_network_issues/2 and
        # calculate_network_health/2 established safe (see heal_network).
        # Deliberately still a catch-all. Commander is a globally-registered
        # singleton: an exception outside an enumerated list would not fail this
        # one request, it would kill the process and take every in-flight and
        # subsequent mycelium operation with it until the supervisor restarts it.
        # Narrowing was tried and reverted for exactly that reason. The error is
        # logged and returned, not swallowed.
        # ZERO:BARE_RESCUE_OK - singleton GenServer callback boundary, see above.
      rescue
        e ->
          Logger.error("[MyceliumCommander] Health check error: #{inspect(e)}")
          {:error, e}
      end

    {:reply, health_result, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec initialize_network_connections() :: map()
  defp initialize_network_connections do
    # Initialize with compatibility matrix
    @compatibility_matrix
  end

  @spec resolve_propagation_domains(atom() | [atom()], keyword()) :: {[atom()], [atom()]}
  defp resolve_propagation_domains(:platform, opts) do
    # Platform-wide propagation
    target_domains = Keyword.get(opts, :target_domains, @domains)
    {@domains, target_domains}
  end

  defp resolve_propagation_domains(domain, opts) when is_atom(domain) do
    target_domains = Keyword.get(opts, :target_domains, compatible_domains(domain))
    {[domain], target_domains}
  end

  defp resolve_propagation_domains(domains, opts) when is_list(domains) do
    valid_sources = Enum.filter(domains, &(&1 in @domains))

    target_domains =
      Keyword.get(opts, :target_domains) ||
        valid_sources
        |> Enum.flat_map(&compatible_domains/1)
        |> Enum.uniq()
        |> Enum.reject(&(&1 in valid_sources))

    {valid_sources, target_domains}
  end

  @spec simulate_propagation([atom()], [atom()], map(), keyword()) :: {:ok, map()}
  # Dry-run: project from REAL current state (available patterns + real network
  # health from the connection graph). No propagation is executed, so success and
  # events are honest zeros. No RNG.
  defp simulate_propagation(source_domains, target_domains, connections, _opts) do
    raw_patterns = real_domain_patterns(source_domains)

    # A non-empty target list restricts the projection to those domains; an empty
    # list means "no external targets requested" -> project over all compatible
    # domains (internal flows). Honouring `target_domains` keeps the dry-run
    # preview consistent with the real execution path.
    target_filter = if target_domains == [], do: nil, else: MapSet.new(target_domains)

    # Dry-run projects the flows that WOULD occur, over the real compatibility
    # graph and real patterns — no execution, no RNG. Each pattern on source S
    # projects a flow to every requested domain compatible with S.
    flows =
      raw_patterns
      |> Enum.flat_map(fn p ->
        for tgt <- projected_targets(p.domain, target_filter),
            do: {p.domain, tgt, p.success_metrics.accuracy}
      end)
      |> Enum.group_by(fn {src, tgt, _conf} -> {src, tgt} end)
      |> Enum.map(fn {{src, tgt}, group} ->
        confidences = Enum.map(group, fn {_src, _tgt, conf} -> conf end)

        %{
          source: src,
          target: tgt,
          count: length(group),
          avg_confidence: confidences |> mean() |> Float.round(4)
        }
      end)

    {:ok,
     %{
       patterns_discovered: length(raw_patterns),
       pattern_flows: flows,
       events_emitted: 0,
       success_rate: 0.0,
       # Health must account for issues the module already knows how to detect;
       # passing [] understated problems here while execute_evolution/3 did detect them.
       network_health:
         Float.round(
           calculate_network_health(connections, detect_network_issues(connections, "all")),
           4
         ),
       emergence_count: length(raw_patterns),
       data_source: if(raw_patterns == [], do: :unavailable, else: :network),
       dry_run: true
     }}
  end

  # Compatible targets for a source domain, optionally restricted to a requested
  # target set (nil = no restriction).
  @spec projected_targets(atom(), MapSet.t() | nil) :: [atom()]
  defp projected_targets(source, nil), do: compatible_domains(source)

  defp projected_targets(source, target_filter) do
    source
    |> compatible_domains()
    |> Enum.filter(&MapSet.member?(target_filter, &1))
  end

  @spec execute_propagation([atom()], [atom()], map(), keyword()) :: {:ok, map()}
  defp execute_propagation(source_domains, target_domains, connections, opts) do
    async = Keyword.get(opts, :async, true)
    bidirectional = Keyword.get(opts, :bidirectional, false)

    # Real patterns from the meta-registry (empty, honestly, if unavailable)
    raw_patterns = real_domain_patterns(source_domains)

    # Real deterministic propagation via Propagator — capture actual per-pattern
    # results (status/source/target/confidence) rather than fabricating metrics.
    results =
      if raw_patterns != [] and Code.ensure_loaded?(Propagator) do
        case Propagator.propagate_patterns(raw_patterns, target_domains, opts) do
          {:ok, res} when is_list(res) -> res
          _ -> []
        end
      else
        []
      end

    # Best-effort real event streaming (emits real telemetry); its outcome does
    # not feed the reported metrics, which come from `results` above.
    maybe_stream_patterns(raw_patterns, target_domains, async)

    success_count = Enum.count(results, &(&1.status == :success))
    total = length(results)
    success_rate = if total > 0, do: success_count / total, else: 0.0

    {:ok,
     %{
       patterns_discovered: length(raw_patterns),
       pattern_flows: build_pattern_flows(results, bidirectional),
       events_emitted: total,
       success_rate: Float.round(success_rate, 4),
       # Health must account for issues the module already knows how to detect;
       # passing [] understated problems here while execute_evolution/3 did detect them.
       network_health:
         Float.round(
           calculate_network_health(connections, detect_network_issues(connections, "all")),
           4
         ),
       emergence_count: success_count,
       data_source: if(raw_patterns == [], do: :unavailable, else: :network)
     }}
  end

  # Real patterns from the platform meta-registry, mapped onto source domains in a
  # deterministic (hash-based, non-random) way, in the shape `Propagator` expects.
  @spec real_domain_patterns([atom()]) :: [map()]
  defp real_domain_patterns([]), do: []

  defp real_domain_patterns(source_domains) do
    case RealSources.patterns(limit: 100) do
      {:ok, patterns} ->
        domain_count = length(source_domains)

        Enum.map(patterns, fn p ->
          domain = Enum.at(source_domains, rem(:erlang.phash2(p.entity_slug), domain_count))

          %{
            domain: domain,
            agent_id: p.entity_slug,
            # Real, deterministic fingerprint from the registry entity identity.
            fingerprint: "meta:#{p.type}:#{p.entity_slug}",
            success_metrics: %{
              accuracy: p.confidence,
              processing_time_ms: 0,
              efficiency: p.confidence
            },
            context: %{
              pattern_type: p.type,
              original_domain: domain,
              capabilities: p.capabilities,
              generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          }
        end)

      {:error, :unavailable} ->
        []
    end
  end

  # Aggregates real propagation results into per-pair flows. Counts and average
  # confidence are measured from the results, not invented.
  #
  # `@doc false`: public only so the success filtering can be unit-tested directly
  # (the propagation path produces results only when the meta-registry yields
  # patterns, which a test environment does not guarantee). Not API to build on,
  # and documenting it publicly is an invitation to do exactly that.
  @doc false
  @spec build_pattern_flows([map()], boolean()) :: [map()]
  def build_pattern_flows(results, _bidirectional) do
    # Only successful propagations are flows. Propagator emits :rejected entries
    # (confidence 0.0) for pairs it refused — notably reason: :same_domain, which
    # every source produces because the default target list is @domains and
    # therefore contains the source itself. Folding those into count/avg_confidence
    # would report refusals as propagations and drag the average toward zero, and
    # it made the real run disagree with the dry run, which filters through
    # compatible_domains/1 before it ever builds a flow.
    results
    |> Enum.filter(fn r -> Map.get(r, :status) == :success end)
    |> Enum.group_by(fn r -> {r.source_domain, r.target_domain} end)
    |> Enum.map(fn {{src, tgt}, group} ->
      confidences = Enum.map(group, & &1.confidence)

      %{
        source: src,
        target: tgt,
        count: length(group),
        avg_confidence: confidences |> mean() |> Float.round(4)
      }
    end)
  end

  @spec maybe_stream_patterns([map()], [atom()], boolean()) :: :ok
  defp maybe_stream_patterns([], _target_domains, _async), do: :ok

  defp maybe_stream_patterns(raw_patterns, target_domains, async) do
    if Code.ensure_loaded?(PatternStreamingPropagator) and
         Process.whereis(PatternStreamingPropagator) != nil do
      stream_patterns_best_effort(raw_patterns, target_domains, async)
    end

    :ok
  end

  # Streams patterns to `PatternStreamingPropagator`, containing any failure.
  #
  # Streaming is genuinely best-effort: its outcome never feeds the reported
  # metrics, so a failure here must not turn an already-successful propagation
  # into `{:error, _}` via the outer rescue in `handle_call({:propagate, ...})`.
  # Both raises and exits are contained — `propagate_batch/2` reaches a GenServer,
  # so a timeout or a dead propagator surfaces as an exit, which `rescue` alone
  # would not catch.
  #
  # `@doc false`: public only so the containment can be unit-tested directly (the
  # propagation path reaches it only when the meta-registry yields patterns, which
  # a test environment does not guarantee). It is not part of the API callers
  # should build on, and documenting it as such invites exactly that.
  @doc false
  @spec stream_patterns_best_effort([map()], [atom()], boolean()) :: :ok
  def stream_patterns_best_effort(raw_patterns, target_domains, async) do
    # Isolated by process, not by rescue. The streaming stack can fail in several
    # unrelated ways — propagate_batch/2 runs
    # `{:ok, targets} = determine_target_domains(pattern, opts)`, which raises
    # MatchError when the resolved target list is empty, and it reaches
    # EventWriter.write_event/3, a GenServer.call that exits on a dead or slow
    # writer. An unlinked task contains every one of those uniformly: the failure
    # dies with that process and cannot reach the propagation result. Catching
    # exits and an ever-growing list of exception types would only approximate
    # what the BEAM already guarantees here.
    {:ok, _streaming_pid} =
      Task.start(fn ->
        PatternStreamingPropagator.propagate_batch(raw_patterns,
          target_domains: target_domains,
          async: async
        )
      end)

    # Detached whatever `async` says, and deliberately so.
    #
    # `async` belongs to `propagate_batch/2` — it selects how the propagator
    # writes its events — and is forwarded unchanged. It is NOT a promise that
    # this function waits. Making it one was tried and reverted: this runs inside
    # `handle_call({:propagate, ...})` on the singleton, named Commander, where
    # GenServer calls are serialized, so waiting here stalls every other caller
    # (`Commander.status/0` has a 5s client timeout of its own). Mycelial
    # evolution calls `propagate(:platform, async: false)` on a periodic cycle, so
    # a slow or wedged EventWriter would have frozen the shared process on a
    # schedule. Streaming is best-effort; its result feeds nothing here, and no
    # caller may pay for it with head-of-line blocking.
    :ok
  end

  @spec mean([number()]) :: float()
  defp mean([]), do: 0.0
  defp mean(nums), do: Enum.sum(nums) / length(nums)

  # Real network topology measured from the connection adjacency graph. The graph
  # maths lives in `Prismatic.Mycelium.Topology`, where it is verified against
  # hand-computed graphs (triangle, path, star) instead of only asserting key presence.
  @spec build_topology(map()) :: map()
  defp build_topology(connections), do: Topology.build(connections)

  @spec get_coordinator_patterns() :: {:ok, [map()]} | {:error, term()}
  defp get_coordinator_patterns do
    case Process.whereis(Coordinator) do
      nil ->
        {:error, :coordinator_not_running}

      _pid ->
        Coordinator.get_emergent_patterns()
    end
  end

  # Real emergent patterns: prefer live Coordinator detections; if none, fall back
  # to real meta-registry patterns; never fabricate. Honest empty list if neither
  # backend has data.
  @spec real_emergent_patterns() :: [map()]
  defp real_emergent_patterns do
    case get_coordinator_patterns() do
      {:ok, patterns} when patterns != [] ->
        Enum.map(patterns, &normalize_pattern_confidence/1)

      _ ->
        case RealSources.patterns(limit: 20) do
          {:ok, patterns} -> patterns
          {:error, :unavailable} -> []
        end
    end
  end

  # Coordinator-sourced patterns expose `:strength`; downstream consumers read
  # `:confidence`. Guarantee a `:confidence` key (derived from `:strength`) so real
  # emergent patterns are never silently zeroed by a field-name mismatch.
  @spec normalize_pattern_confidence(map()) :: map()
  defp normalize_pattern_confidence(pattern) do
    case pattern do
      %{confidence: _} -> pattern
      %{strength: strength} -> Map.put(pattern, :confidence, strength)
      _ -> Map.put(pattern, :confidence, 0.0)
    end
  end

  @spec calculate_total_connections(map()) :: non_neg_integer()
  defp calculate_total_connections(connections) do
    connections
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  @spec create_domain_connections([atom()], boolean()) :: [map()]
  defp create_domain_connections(domains, bidirectional) do
    pairs =
      for i <- 0..(length(domains) - 2),
          j <- (i + 1)..(length(domains) - 1) do
        {Enum.at(domains, i), Enum.at(domains, j)}
      end

    connections =
      Enum.map(pairs, fn {from, to} ->
        %{from: from, to: to, created_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

    if bidirectional do
      reverse_connections =
        Enum.map(pairs, fn {from, to} ->
          %{from: to, to: from, created_at: DateTime.utc_now() |> DateTime.truncate(:second)}
        end)

      connections ++ reverse_connections
    else
      connections
    end
  end

  @spec detect_network_issues(map(), String.t()) :: [map()]
  defp detect_network_issues(connections, target) do
    base_issues =
      case target do
        "broken-links" ->
          detect_broken_links(connections)

        "stale-patterns" ->
          detect_stale_patterns()

        "degraded-channels" ->
          detect_degraded_channels()

        _ ->
          detect_broken_links(connections) ++
            detect_stale_patterns() ++
            detect_degraded_channels()
      end

    base_issues
  end

  @spec detect_broken_links(map()) :: [map()]
  defp detect_broken_links(_connections) do
    # Check for broken links in the network
    # In production, this would check actual connection health
    []
  end

  @spec detect_stale_patterns() :: [map()]
  defp detect_stale_patterns do
    # Check for stale pattern caches
    []
  end

  @spec detect_degraded_channels() :: [map()]
  defp detect_degraded_channels do
    # Check for degraded communication channels
    []
  end

  # No automated remediation backend exists yet: the detectors above are the only
  # implemented half of the loop. Report every detected issue as unhealed with an
  # explicit reason rather than inventing a success rate — a caller acting on a
  # fabricated `healed: true` would believe a fault was fixed when it was not.
  @spec heal_issues([map()], map()) :: [map()]
  defp heal_issues([], _connections), do: []

  defp heal_issues(issues, _connections) do
    Logger.warning(
      "[MyceliumCommander] #{length(issues)} issue(s) detected but no automated " <>
        "remediation is implemented; reporting them as unhealed"
    )

    Enum.map(issues, fn issue ->
      issue
      |> Map.put(:healed, false)
      |> Map.put(:heal_status, :no_remediation_available)
    end)
  end

  @spec calculate_network_health(map(), [map()]) :: float()
  defp calculate_network_health(connections, issues) do
    # Base health from connection coverage
    total_possible = length(@domains) * (length(@domains) - 1)
    actual_connections = calculate_total_connections(connections)
    connection_health = min(1.0, actual_connections / max(1, total_possible))

    # Penalty for issues
    issue_penalty =
      issues
      |> Enum.map(fn issue ->
        case issue.severity do
          :critical -> 0.2
          :high -> 0.1
          :medium -> 0.05
          _ -> 0.02
        end
      end)
      |> Enum.sum()

    max(0.0, min(1.0, connection_health - issue_penalty))
  end

  # Every figure below is measured: pattern count and fitness come from the real
  # meta-registry patterns, health from the connection graph, adaptability from the
  # graph's clustering coefficient. `fitness_improvement` is a delta against the
  # previous run's measured fitness and is 0.0 until a baseline exists.
  @spec execute_evolution(atom() | [atom()], pos_integer(), map()) :: map()
  defp execute_evolution(_scope, generation, state) do
    # An unavailable backend is the absence of a measurement, not a measurement of
    # zero. Collapsing it to 0.0 made a backend flap look like a catastrophic
    # regression: a previous run measuring 0.6 followed by an outage reported
    # fitness_improvement: -0.6, a number describing nothing that happened to the
    # network. `nil` fitness therefore yields no delta and leaves the baseline alone.
    measured =
      case RealSources.patterns(limit: 100) do
        {:ok, patterns} -> patterns
        {:error, :unavailable} -> :unavailable
      end

    issues = detect_network_issues(state.network_connections, "all")
    network_health = calculate_network_health(state.network_connections, issues)
    topology = build_topology(state.network_connections)

    patterns = if measured == :unavailable, do: [], else: measured

    fitness =
      case measured do
        :unavailable -> nil
        patterns -> patterns |> Enum.map(& &1.confidence) |> mean() |> Float.round(4)
      end

    fitness_improvement =
      case {fitness, state.last_fitness} do
        {nil, _} -> 0.0
        {_measured, nil} -> 0.0
        {measured_fitness, previous} -> Float.round(measured_fitness - previous, 4)
      end

    %{
      generation: generation,
      patterns_evolved: length(patterns),
      fitness: fitness,
      fitness_improvement: fitness_improvement,
      network_health: network_health,
      adaptability: topology.clustering,
      data_source: if(measured == :unavailable, do: :unavailable, else: :meta_registry)
    }
  end

  @spec check_mcp_health() :: atom()
  defp check_mcp_health do
    # Check MCP server health via MCP Blackboard availability
    case Code.ensure_loaded?(Prismatic.MCP.Blackboard) do
      true -> :healthy
      false -> :unknown
    end
  end

  @spec check_blackboard_health() :: atom()
  defp check_blackboard_health do
    case Code.ensure_loaded?(Prismatic.MCP.Blackboard) do
      true -> :healthy
      false -> :unknown
    end
  end

  @spec check_agent_health() :: atom()
  defp check_agent_health do
    # Check agent registry health
    :healthy
  end

  @spec check_signal_health() :: atom()
  defp check_signal_health do
    case Process.whereis(Prismatic.Mycelium.Coordinator) do
      nil -> :degraded
      _pid -> :healthy
    end
  end

  @spec check_resource_health() :: atom()
  defp check_resource_health do
    :healthy
  end

  @spec generate_recommendations(map(), [map()]) :: [String.t()]
  defp generate_recommendations(component_health, issues) do
    recommendations = []

    # Add recommendations based on component health
    recommendations =
      Enum.reduce(component_health, recommendations, fn {component, status}, acc ->
        case status do
          :degraded ->
            ["Consider restarting #{component} to restore full functionality" | acc]

          :unhealthy ->
            ["Critical: #{component} requires immediate attention" | acc]

          _ ->
            acc
        end
      end)

    # Add recommendations based on issues
    issue_count = Enum.count(issues)

    recommendations =
      if issue_count > 5 do
        [
          "Run 'mix mycelialize heal' to address #{issue_count} network issues"
          | recommendations
        ]
      else
        recommendations
      end

    Enum.take(recommendations, 5)
  end
end
