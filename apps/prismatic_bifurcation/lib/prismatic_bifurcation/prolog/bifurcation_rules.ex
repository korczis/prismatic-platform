defmodule PrismaticBifurcation.Prolog.BifurcationRules do
  @moduledoc """
  Prolog-based Bifurcation Rule Engine.

  Provides logical reasoning capabilities for bifurcation analysis using
  the PrismaticLogicProlog inference engine.

  ## Core Rule Sets

  1. **Bifurcation Type Classification** - Rules for detecting bifurcation types
  2. **Epistemic Reasoning** - NABLA axiom enforcement
  3. **VETO Authority Rules** - Decision blocking logic
  4. **HALT Decision Rules** - Non-action optimality
  5. **Trinity Gate Validation** - 4-layer validation rules

  ## Integration

  This module bridges the mathematical bifurcation engine with
  logical reasoning capabilities, enabling:

  - Declarative bifurcation rules
  - Backtracking search for bifurcation patterns
  - Epistemic constraint satisfaction
  - Stack-based conversation mode reasoning

  ## Examples

      # Initialize rule engine
      {:ok, engine} = BifurcationRules.start_link()

      # Query bifurcation type
      {:ok, types} = BifurcationRules.classify_bifurcation(engine, eigenvalues)

      # Check VETO conditions
      {:ok, veto?} = BifurcationRules.should_veto?(engine, context)

  """

  use GenServer

  alias PrismaticLogicProlog.KnowledgeBase

  require Logger

  @type t :: pid()
  @type eigenvalue :: %{real: float(), imaginary: float()}
  @type classification_result :: {:ok, [atom()]} | {:error, term()}

  # ---------------------------------------------------------------------------
  # GenServer Callbacks
  # ---------------------------------------------------------------------------

  @doc """
  Start the bifurcation rule engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    case KnowledgeBase.start_link() do
      {:ok, kb} ->
        # Load all bifurcation rules
        load_bifurcation_rules(kb)
        load_epistemic_rules(kb)
        load_veto_rules(kb)
        load_halt_rules(kb)
        load_trinity_gate_rules(kb)
        load_nabla_axiom_rules(kb)
        load_stack_mode_rules(kb)

        Logger.info("BifurcationRules: Knowledge base initialized with all rule sets")
        {:ok, %{kb: kb}}

      {:error, reason} ->
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:classify_bifurcation, eigenvalues}, _from, state) do
    result = do_classify_bifurcation(state.kb, eigenvalues)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:should_veto?, context}, _from, state) do
    result = do_check_veto(state.kb, context)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:check_halt_optimality, decision_state}, _from, state) do
    result = do_check_halt(state.kb, decision_state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:validate_trinity_gate, context}, _from, state) do
    result = do_validate_trinity_gate(state.kb, context)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:check_axioms, detection}, _from, state) do
    result = do_check_axioms(state.kb, detection)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:query, goal}, _from, state) do
    result = do_query(state.kb, goal)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = KnowledgeBase.stats(state.kb)
    {:reply, {:ok, stats}, state}
  end

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Classify bifurcation type based on eigenvalues using Prolog rules.

  ## Examples

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_classify_1)
      iex> eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]
      iex> {:ok, types} = PrismaticBifurcation.Prolog.BifurcationRules.classify_bifurcation(engine, eigenvalues)
      iex> :hopf in types
      true
      iex> GenServer.stop(engine)
      :ok

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_classify_2)
      iex> eigenvalues = [%{real: 0.0, imaginary: 0.0}, %{real: -1.0, imaginary: 0.0}]
      iex> {:ok, types} = PrismaticBifurcation.Prolog.BifurcationRules.classify_bifurcation(engine, eigenvalues)
      iex> :saddle_node in types
      true
      iex> GenServer.stop(engine)
      :ok

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_classify_3)
      iex> eigenvalues = []
      iex> {:ok, types} = PrismaticBifurcation.Prolog.BifurcationRules.classify_bifurcation(engine, eigenvalues)
      iex> types
      []
      iex> GenServer.stop(engine)
      :ok

  """
  @spec classify_bifurcation(t(), [eigenvalue()]) :: classification_result()
  def classify_bifurcation(engine, eigenvalues) do
    GenServer.call(engine, {:classify_bifurcation, eigenvalues}, 15_000)
  end

  @doc """
  Check if decision should be vetoed based on epistemic context.

  ## Examples

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_veto_1)
      iex> context = %{confidence: 0.3, signals: [], trinity_gate: :failed}
      iex> {:ok, should_veto} = PrismaticBifurcation.Prolog.BifurcationRules.should_veto?(engine, context)
      iex> should_veto
      true
      iex> GenServer.stop(engine)
      :ok

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_veto_2)
      iex> context = %{confidence: 0.8, signals: [%{}, %{}], trinity_gate: :passed}
      iex> {:ok, should_veto} = PrismaticBifurcation.Prolog.BifurcationRules.should_veto?(engine, context)
      iex> is_boolean(should_veto)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec should_veto?(t(), map()) :: {:ok, boolean()} | {:error, term()}
  def should_veto?(engine, context) do
    GenServer.call(engine, {:should_veto?, context}, 15_000)
  end

  @doc """
  Check if HALT is the optimal decision.

  ## Examples

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_halt_1)
      iex> state = %{uncertainty: 0.8, confidence: 0.3}
      iex> {:ok, halt_optimal} = PrismaticBifurcation.Prolog.BifurcationRules.halt_optimal?(engine, state)
      iex> halt_optimal
      true
      iex> GenServer.stop(engine)
      :ok

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_halt_2)
      iex> state = %{uncertainty: 0.2, confidence: 0.9}
      iex> {:ok, halt_optimal} = PrismaticBifurcation.Prolog.BifurcationRules.halt_optimal?(engine, state)
      iex> is_boolean(halt_optimal)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec halt_optimal?(t(), map()) :: {:ok, boolean()} | {:error, term()}
  def halt_optimal?(engine, decision_state) do
    GenServer.call(engine, {:check_halt_optimality, decision_state}, 15_000)
  end

  @doc """
  Validate Trinity Gate layers.

  ## Examples

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_trinity_1)
      iex> context = %{structural: :passed, logical: :passed, formal: :passed, consciousness: :passed}
      iex> {:ok, passed} = PrismaticBifurcation.Prolog.BifurcationRules.validate_trinity_gate(engine, context)
      iex> passed
      true
      iex> GenServer.stop(engine)
      :ok

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_trinity_2)
      iex> context = %{structural: :failed, logical: :passed, formal: :passed, consciousness: :passed}
      iex> {:ok, passed} = PrismaticBifurcation.Prolog.BifurcationRules.validate_trinity_gate(engine, context)
      iex> passed
      false
      iex> GenServer.stop(engine)
      :ok

  """
  @spec validate_trinity_gate(t(), map()) :: {:ok, boolean()} | {:error, term()}
  def validate_trinity_gate(engine, context) do
    GenServer.call(engine, {:validate_trinity_gate, context}, 15_000)
  end

  @doc """
  Check NABLA axiom compliance for detection result.

  ## Examples

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_axioms_1)
      iex> detection = %{
      ...>   signals: [
      ...>     %{timestamp: DateTime.utc_now(), source: "detector_1"},
      ...>     %{timestamp: DateTime.utc_now(), source: "detector_2"}
      ...>   ],
      ...>   force_conclusion: false
      ...> }
      iex> {:ok, result} = PrismaticBifurcation.Prolog.BifurcationRules.check_axioms(engine, detection)
      iex> is_map(result)
      true
      iex> Map.has_key?(result, :compliant)
      true
      iex> Map.has_key?(result, :axioms)
      true
      iex> GenServer.stop(engine)
      :ok

      iex> {:ok, engine} = PrismaticBifurcation.Prolog.BifurcationRules.start_link(name: :doctest_axioms_2)
      iex> detection = %{signals: []}
      iex> {:ok, result} = PrismaticBifurcation.Prolog.BifurcationRules.check_axioms(engine, detection)
      iex> result.compliant
      false
      iex> GenServer.stop(engine)
      :ok

  """
  @spec check_axioms(t(), map()) :: {:ok, map()} | {:error, term()}
  def check_axioms(engine, detection) do
    GenServer.call(engine, {:check_axioms, detection}, 15_000)
  end

  @doc """
  Execute raw Prolog query.

  ## Examples

      goal = {:compound, :bifurcation_type, [{:var, "Type"}, {:atom, :hopf}]}
      {:ok, solutions} = BifurcationRules.query(engine, goal)

  """
  @spec query(t(), term()) :: {:ok, [map()]} | {:error, term()}
  def query(engine, goal) do
    GenServer.call(engine, {:query, goal}, 15_000)
  end

  @doc """
  Get knowledge base statistics.
  """
  @spec stats(t()) :: {:ok, map()}
  def stats(engine) do
    GenServer.call(engine, :stats, 15_000)
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - Bifurcation Classification
  # ---------------------------------------------------------------------------

  defp load_bifurcation_rules(kb) do
    # Bifurcation type facts
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :saddle_node}, {:atom, 1}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :pitchfork}, {:atom, 1}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :hopf}, {:atom, 1}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :period_doubling}, {:atom, 1}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :bogdanov_takens}, {:atom, 2}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :cusp}, {:atom, 2}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :double_hopf}, {:atom, 2}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :boundary_crisis}, {:atom, 1}]})
    KnowledgeBase.assert_fact(kb, {:compound, :codimension, [{:atom, :interior_crisis}, {:atom, 1}]})

    # Classification rules

    # Saddle-node: single zero eigenvalue
    # saddle_node_condition(Eigenvalues) :- zero_count(Eigenvalues, 1).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :saddle_node_condition, [{:var, "Eigenvalues"}]},
      [
        {:compound, :zero_eigenvalue_count, [{:var, "Eigenvalues"}, {:atom, 1}]}
      ]
    )

    # Hopf: conjugate imaginary pair
    # hopf_condition(Eigenvalues) :- has_conjugate_pair(Eigenvalues).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :hopf_condition, [{:var, "Eigenvalues"}]},
      [
        {:compound, :has_conjugate_imaginary_pair, [{:var, "Eigenvalues"}]}
      ]
    )

    # Pitchfork: zero eigenvalue + symmetry
    # pitchfork_condition(Eigenvalues, Symmetry) :- zero_count(Eigenvalues, 1), symmetry(Symmetry, z2).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :pitchfork_condition, [{:var, "Eigenvalues"}, {:var, "Symmetry"}]},
      [
        {:compound, :zero_eigenvalue_count, [{:var, "Eigenvalues"}, {:atom, 1}]},
        {:compound, :symmetry_type, [{:var, "Symmetry"}, {:atom, :z2}]}
      ]
    )

    # Period doubling: eigenvalue at -1
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :period_doubling_condition, [{:var, "Eigenvalues"}]},
      [
        {:compound, :has_eigenvalue_at_minus_one, [{:var, "Eigenvalues"}]}
      ]
    )

    # Bogdanov-Takens: double zero eigenvalue
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :bogdanov_takens_condition, [{:var, "Eigenvalues"}]},
      [
        {:compound, :zero_eigenvalue_count, [{:var, "Eigenvalues"}, {:atom, 2}]}
      ]
    )

    # Classification rule
    # classify(Eigenvalues, Type) :- saddle_node_condition(Eigenvalues), Type = saddle_node.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_bifurcation, [{:var, "Eigenvalues"}, {:atom, :saddle_node}]},
      [
        {:compound, :saddle_node_condition, [{:var, "Eigenvalues"}]}
      ]
    )

    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_bifurcation, [{:var, "Eigenvalues"}, {:atom, :hopf}]},
      [
        {:compound, :hopf_condition, [{:var, "Eigenvalues"}]}
      ]
    )

    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_bifurcation, [{:var, "Eigenvalues"}, {:atom, :period_doubling}]},
      [
        {:compound, :period_doubling_condition, [{:var, "Eigenvalues"}]}
      ]
    )

    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_bifurcation, [{:var, "Eigenvalues"}, {:atom, :bogdanov_takens}]},
      [
        {:compound, :bogdanov_takens_condition, [{:var, "Eigenvalues"}]}
      ]
    )

    Logger.debug("BifurcationRules: Bifurcation classification rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - Epistemic Reasoning
  # ---------------------------------------------------------------------------

  defp load_epistemic_rules(kb) do
    # Confidence levels
    KnowledgeBase.assert_fact(kb, {:compound, :confidence_threshold, [{:atom, :default}, {:atom, 0.6}]})
    KnowledgeBase.assert_fact(kb, {:compound, :confidence_threshold, [{:atom, :nmnd_transition}, {:atom, 0.95}]})
    KnowledgeBase.assert_fact(kb, {:compound, :confidence_threshold, [{:atom, :high_certainty}, {:atom, 0.9}]})

    # Epistemic state rules
    # epistemic_crisis(State) :- confidence(State, C), C < 0.3.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :epistemic_crisis, [{:var, "State"}]},
      [
        {:compound, :confidence, [{:var, "State"}, {:var, "C"}]},
        {:compound, :less_than, [{:var, "C"}, {:atom, 0.3}]}
      ]
    )

    # High uncertainty rule
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :high_uncertainty, [{:var, "State"}]},
      [
        {:compound, :uncertainty, [{:var, "State"}, {:var, "U"}]},
        {:compound, :greater_than, [{:var, "U"}, {:atom, 0.7}]}
      ]
    )

    # Knowledge boundary crossing
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :knowledge_boundary_crossed, [{:var, "State"}]},
      [
        {:compound, :prediction_horizon, [{:var, "State"}, {:var, "H"}]},
        {:compound, :less_than, [{:var, "H"}, {:atom, 5}]}
      ]
    )

    Logger.debug("BifurcationRules: Epistemic reasoning rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - VETO Authority
  # ---------------------------------------------------------------------------

  defp load_veto_rules(kb) do
    # VETO reason facts
    KnowledgeBase.assert_fact(kb, {:compound, :veto_reason, [{:atom, :low_confidence}]})
    KnowledgeBase.assert_fact(kb, {:compound, :veto_reason, [{:atom, :trinity_gate_failure}]})
    KnowledgeBase.assert_fact(kb, {:compound, :veto_reason, [{:atom, :ignorance_required}]})
    KnowledgeBase.assert_fact(kb, {:compound, :veto_reason, [{:atom, :knowledge_boundary_violation}]})
    KnowledgeBase.assert_fact(kb, {:compound, :veto_reason, [{:atom, :axiom_violation}]})
    KnowledgeBase.assert_fact(kb, {:compound, :veto_reason, [{:atom, :halt_required}]})

    # VETO condition rules
    # should_veto(Context, low_confidence) :- confidence(Context, C), C < 0.6.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :should_veto, [{:var, "Context"}, {:atom, :low_confidence}]},
      [
        {:compound, :confidence, [{:var, "Context"}, {:var, "C"}]},
        {:compound, :less_than, [{:var, "C"}, {:atom, 0.6}]}
      ]
    )

    # should_veto(Context, trinity_gate_failure) :- trinity_gate(Context, failed).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :should_veto, [{:var, "Context"}, {:atom, :trinity_gate_failure}]},
      [
        {:compound, :trinity_gate_status, [{:var, "Context"}, {:atom, :failed}]}
      ]
    )

    # should_veto(Context, axiom_violation) :- signal_count(Context, N), N < 2.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :should_veto, [{:var, "Context"}, {:atom, :axiom_violation}]},
      [
        {:compound, :signal_count, [{:var, "Context"}, {:var, "N"}]},
        {:compound, :less_than, [{:var, "N"}, {:atom, 2}]}
      ]
    )

    # should_veto(Context, knowledge_boundary_violation) :- knowledge_boundary_crossed(Context).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :should_veto, [{:var, "Context"}, {:atom, :knowledge_boundary_violation}]},
      [
        {:compound, :knowledge_boundary_crossed, [{:var, "Context"}]}
      ]
    )

    # Proceed rule (negation as failure pattern)
    # may_proceed(Context) :- not(should_veto(Context, _)).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :may_proceed, [{:var, "Context"}]},
      [
        {:compound, :confidence, [{:var, "Context"}, {:var, "C"}]},
        {:compound, :greater_equal, [{:var, "C"}, {:atom, 0.6}]},
        {:compound, :trinity_gate_status, [{:var, "Context"}, {:atom, :passed}]},
        {:compound, :signal_count, [{:var, "Context"}, {:var, "N"}]},
        {:compound, :greater_equal, [{:var, "N"}, {:atom, 2}]}
      ]
    )

    Logger.debug("BifurcationRules: VETO authority rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - HALT Decision
  # ---------------------------------------------------------------------------

  defp load_halt_rules(kb) do
    # HALT type facts
    KnowledgeBase.assert_fact(kb, {:compound, :halt_type, [{:atom, :gather_data}]})
    KnowledgeBase.assert_fact(kb, {:compound, :halt_type, [{:atom, :resolve_contradiction}]})
    KnowledgeBase.assert_fact(kb, {:compound, :halt_type, [{:atom, :await_clarity}]})
    KnowledgeBase.assert_fact(kb, {:compound, :halt_type, [{:atom, :escalate}]})
    KnowledgeBase.assert_fact(kb, {:compound, :halt_type, [{:atom, :indefinite}]})

    # Duration estimates (in hours)
    KnowledgeBase.assert_fact(kb, {:compound, :halt_duration, [{:atom, :gather_data}, {:atom, 24}]})
    KnowledgeBase.assert_fact(kb, {:compound, :halt_duration, [{:atom, :resolve_contradiction}, {:atom, 72}]})
    KnowledgeBase.assert_fact(kb, {:compound, :halt_duration, [{:atom, :await_clarity}, {:atom, 168}]})

    # HALT optimality rules
    # halt_optimal(State) :- uncertainty(State, U), U > 0.7.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :halt_optimal, [{:var, "State"}]},
      [
        {:compound, :uncertainty, [{:var, "State"}, {:var, "U"}]},
        {:compound, :greater_than, [{:var, "U"}, {:atom, 0.7}]}
      ]
    )

    # halt_optimal(State) :- confidence(State, C), C < 0.4.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :halt_optimal, [{:var, "State"}]},
      [
        {:compound, :confidence, [{:var, "State"}, {:var, "C"}]},
        {:compound, :less_than, [{:var, "C"}, {:atom, 0.4}]}
      ]
    )

    # HALT type classification
    # classify_halt(State, gather_data) :- signal_count(State, N), N < 3.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_halt, [{:var, "State"}, {:atom, :gather_data}]},
      [
        {:compound, :signal_count, [{:var, "State"}, {:var, "N"}]},
        {:compound, :less_than, [{:var, "N"}, {:atom, 3}]}
      ]
    )

    # classify_halt(State, resolve_contradiction) :- has_contradictions(State).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_halt, [{:var, "State"}, {:atom, :resolve_contradiction}]},
      [
        {:compound, :has_contradictions, [{:var, "State"}]}
      ]
    )

    # classify_halt(State, await_clarity) :- high_uncertainty(State).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :classify_halt, [{:var, "State"}, {:atom, :await_clarity}]},
      [
        {:compound, :high_uncertainty, [{:var, "State"}]}
      ]
    )

    Logger.debug("BifurcationRules: HALT decision rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - Trinity Gate
  # ---------------------------------------------------------------------------

  defp load_trinity_gate_rules(kb) do
    # Layer facts
    KnowledgeBase.assert_fact(kb, {:compound, :trinity_layer, [{:atom, :structural}]})
    KnowledgeBase.assert_fact(kb, {:compound, :trinity_layer, [{:atom, :logical}]})
    KnowledgeBase.assert_fact(kb, {:compound, :trinity_layer, [{:atom, :formal}]})
    KnowledgeBase.assert_fact(kb, {:compound, :trinity_layer, [{:atom, :consciousness}]})

    # Trinity Gate pass rule
    # trinity_gate_passed(Context) :- layer_passed(Context, structural),
    #                                  layer_passed(Context, logical),
    #                                  layer_passed(Context, formal),
    #                                  layer_passed(Context, consciousness).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :trinity_gate_passed, [{:var, "Context"}]},
      [
        {:compound, :layer_passed, [{:var, "Context"}, {:atom, :structural}]},
        {:compound, :layer_passed, [{:var, "Context"}, {:atom, :logical}]},
        {:compound, :layer_passed, [{:var, "Context"}, {:atom, :formal}]},
        {:compound, :layer_passed, [{:var, "Context"}, {:atom, :consciousness}]}
      ]
    )

    # Layer failure blocks gate
    # trinity_gate_blocked(Context, Layer) :- trinity_layer(Layer), not(layer_passed(Context, Layer)).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :trinity_gate_blocked, [{:var, "Context"}, {:var, "Layer"}]},
      [
        {:compound, :trinity_layer, [{:var, "Layer"}]},
        {:compound, :layer_failed, [{:var, "Context"}, {:var, "Layer"}]}
      ]
    )

    Logger.debug("BifurcationRules: Trinity Gate rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - NABLA Axioms
  # ---------------------------------------------------------------------------

  defp load_nabla_axiom_rules(kb) do
    # Axiom facts
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :signal_plurality}, {:atom, :hard}]})
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :contradiction_evidence}, {:atom, :hard}]})
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :absence_informative}, {:atom, :soft}]})
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :time_decay}, {:atom, :hard}]})
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :unknown_valid}, {:atom, :hard}]})
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :source_independence}, {:atom, :soft}]})
    KnowledgeBase.assert_fact(kb, {:compound, :nabla_axiom, [{:atom, :provenance_mandatory}, {:atom, :hard}]})

    # Axiom compliance rules
    # axiom_compliant(Detection, signal_plurality) :- signal_count(Detection, N), N >= 2.
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :signal_plurality}]},
      [
        {:compound, :signal_count, [{:var, "Detection"}, {:var, "N"}]},
        {:compound, :greater_equal, [{:var, "N"}, {:atom, 2}]}
      ]
    )

    # axiom_compliant(Detection, time_decay) :- all_have_timestamps(Detection).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :time_decay}]},
      [
        {:compound, :all_have_timestamps, [{:var, "Detection"}]}
      ]
    )

    # axiom_compliant(Detection, provenance_mandatory) :- all_have_provenance(Detection).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :provenance_mandatory}]},
      [
        {:compound, :all_have_provenance, [{:var, "Detection"}]}
      ]
    )

    # axiom_compliant(Detection, unknown_valid) :- not(force_conclusion(Detection)).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :unknown_valid}]},
      [
        {:compound, :allows_unknown, [{:var, "Detection"}]}
      ]
    )

    # All axioms compliant rule
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :all_axioms_compliant, [{:var, "Detection"}]},
      [
        {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :signal_plurality}]},
        {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :time_decay}]},
        {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :provenance_mandatory}]},
        {:compound, :axiom_compliant, [{:var, "Detection"}, {:atom, :unknown_valid}]}
      ]
    )

    Logger.debug("BifurcationRules: NABLA axiom rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Rule Loading - Stack-Based Conversation Mode
  # ---------------------------------------------------------------------------

  defp load_stack_mode_rules(kb) do
    # Frame operations
    KnowledgeBase.assert_fact(kb, {:compound, :stack_operation, [{:atom, :push}]})
    KnowledgeBase.assert_fact(kb, {:compound, :stack_operation, [{:atom, :pop}]})
    KnowledgeBase.assert_fact(kb, {:compound, :stack_operation, [{:atom, :fork}]})
    KnowledgeBase.assert_fact(kb, {:compound, :stack_operation, [{:atom, :checkpoint}]})
    KnowledgeBase.assert_fact(kb, {:compound, :stack_operation, [{:atom, :goto}]})

    # Frame immutability rule
    # frame_immutable(Frame) :- frame_created(Frame), not(frame_modified(Frame)).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :frame_immutable, [{:var, "Frame"}]},
      [
        {:compound, :frame_created, [{:var, "Frame"}]},
        {:compound, :frame_not_modified, [{:var, "Frame"}]}
      ]
    )

    # Stack context rule
    # active_context(Stack, Frame) :- top_frame(Stack, Frame).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :active_context, [{:var, "Stack"}, {:var, "Frame"}]},
      [
        {:compound, :top_frame, [{:var, "Stack"}, {:var, "Frame"}]}
      ]
    )

    # Cross-branch merging forbidden rule
    # valid_branch_operation(Op) :- stack_operation(Op), not(merge_operation(Op)).
    KnowledgeBase.assert_rule(
      kb,
      {:compound, :valid_branch_operation, [{:var, "Op"}]},
      [
        {:compound, :stack_operation, [{:var, "Op"}]},
        {:compound, :not_merge_operation, [{:var, "Op"}]}
      ]
    )

    Logger.debug("BifurcationRules: Stack-mode conversation rules loaded")
  end

  # ---------------------------------------------------------------------------
  # Query Implementations
  # ---------------------------------------------------------------------------

  defp do_classify_bifurcation(kb, eigenvalues) do
    # Assert eigenvalue facts for this query
    eigenvalue_id = :erlang.unique_integer([:positive])

    Enum.each(eigenvalues, fn ev ->
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :eigenvalue,
         [
           {:atom, eigenvalue_id},
           {:atom, ev.real},
           {:atom, ev.imaginary}
         ]}
      )
    end)

    # Check various conditions
    zero_count = count_zero_eigenvalues(eigenvalues)
    has_conj_pair = has_conjugate_imaginary_pair?(eigenvalues)
    has_minus_one = has_eigenvalue_at_minus_one?(eigenvalues)

    # Assert computed facts
    KnowledgeBase.assert_fact(
      kb,
      {:compound, :zero_eigenvalue_count, [{:atom, eigenvalue_id}, {:atom, zero_count}]}
    )

    if has_conj_pair do
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :has_conjugate_imaginary_pair, [{:atom, eigenvalue_id}]}
      )
    end

    if has_minus_one do
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :has_eigenvalue_at_minus_one, [{:atom, eigenvalue_id}]}
      )
    end

    # Query for classifications
    goal = {:compound, :classify_bifurcation, [{:atom, eigenvalue_id}, {:var, "Type"}]}

    case PrismaticLogicProlog.find_all(kb, goal) do
      solutions when is_list(solutions) ->
        types =
          solutions
          |> Enum.map(fn sol -> Map.get(sol, "Type") end)
          |> Enum.map(&extract_atom/1)
          |> Enum.reject(&is_nil/1)
          |> Enum.uniq()

        {:ok, types}

      _ ->
        {:ok, []}
    end
  rescue
    error -> {:error, {:classification_failed, error}}
  end

  defp do_check_veto(_kb, context) do
    # Perform VETO checks directly in Elixir for reliable evaluation
    # The Prolog KB stores the rules, but evaluation is done here
    # to avoid issues with built-in arithmetic predicates

    confidence = Map.get(context, :confidence, 0.5) || 0.5
    signals = Map.get(context, :signals, []) || []
    signal_count = length(signals)
    trinity_status = Map.get(context, :trinity_gate, :unknown)

    # VETO conditions (any true triggers veto)
    low_confidence = confidence < 0.6
    insufficient_signals = signal_count < 2
    trinity_failed = trinity_status == :failed

    should_veto = low_confidence or insufficient_signals or trinity_failed

    {:ok, should_veto}
  rescue
    error -> {:error, {:veto_check_failed, error}}
  end

  defp do_check_halt(_kb, decision_state) do
    # Perform HALT checks directly in Elixir for reliable evaluation
    # The Prolog KB stores the rules, but evaluation is done here
    # to avoid issues with built-in arithmetic predicates

    uncertainty = Map.get(decision_state, :uncertainty, 0.5)
    confidence = Map.get(decision_state, :confidence, 0.5)

    # HALT is optimal when:
    # 1. Uncertainty is high (> 0.7)
    # 2. Confidence is very low (< 0.4)
    high_uncertainty = uncertainty > 0.7
    very_low_confidence = confidence < 0.4

    halt_optimal = high_uncertainty or very_low_confidence

    {:ok, halt_optimal}
  rescue
    error -> {:error, {:halt_check_failed, error}}
  end

  defp do_validate_trinity_gate(kb, context) do
    context_id = :erlang.unique_integer([:positive])

    # Assert layer status facts
    layers = [:structural, :logical, :formal, :consciousness]

    Enum.each(layers, fn layer ->
      status = Map.get(context, layer, :unknown)

      if status == :passed do
        KnowledgeBase.assert_fact(
          kb,
          {:compound, :layer_passed, [{:atom, context_id}, {:atom, layer}]}
        )
      else
        KnowledgeBase.assert_fact(
          kb,
          {:compound, :layer_failed, [{:atom, context_id}, {:atom, layer}]}
        )
      end
    end)

    # Check Trinity Gate
    goal = {:compound, :trinity_gate_passed, [{:atom, context_id}]}

    case PrismaticLogicProlog.exists?(kb, goal) do
      true -> {:ok, true}
      false -> {:ok, false}
    end
  rescue
    error -> {:error, {:trinity_validation_failed, error}}
  end

  defp do_check_axioms(kb, detection) do
    detection_id = :erlang.unique_integer([:positive])

    # Assert detection facts
    signals = Map.get(detection, :signals, [])
    signal_count = length(signals)

    KnowledgeBase.assert_fact(
      kb,
      {:compound, :signal_count, [{:atom, detection_id}, {:atom, signal_count}]}
    )

    # Check timestamps
    all_have_ts =
      Enum.all?(signals, fn s ->
        Map.has_key?(s, :timestamp) or Map.has_key?(s, :created_at)
      end)

    if all_have_ts do
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :all_have_timestamps, [{:atom, detection_id}]}
      )
    end

    # Check provenance
    all_have_prov =
      Enum.all?(signals, fn s ->
        Map.has_key?(s, :source) or Map.has_key?(s, :provenance) or Map.has_key?(s, :origin)
      end)

    if all_have_prov do
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :all_have_provenance, [{:atom, detection_id}]}
      )
    end

    # Check unknown allowed
    if !Map.get(detection, :force_conclusion, false) do
      KnowledgeBase.assert_fact(
        kb,
        {:compound, :allows_unknown, [{:atom, detection_id}]}
      )
    end

    # Check all axioms
    goal = {:compound, :all_axioms_compliant, [{:atom, detection_id}]}

    compliant = PrismaticLogicProlog.exists?(kb, goal)

    # Get individual axiom status
    axiom_status = check_individual_axioms(kb, detection_id)

    {:ok,
     %{
       compliant: compliant,
       axioms: axiom_status,
       detection_id: detection_id
     }}
  rescue
    error -> {:error, {:axiom_check_failed, error}}
  end

  defp do_query(kb, goal) do
    solutions = PrismaticLogicProlog.find_all(kb, goal)
    {:ok, solutions}
  rescue
    error -> {:error, {:query_failed, error}}
  end

  # ---------------------------------------------------------------------------
  # Helper Functions
  # ---------------------------------------------------------------------------

  defp count_zero_eigenvalues(eigenvalues) do
    epsilon = 1.0e-10

    Enum.count(eigenvalues, fn ev ->
      abs(ev.real) < epsilon and abs(ev.imaginary) < epsilon
    end)
  end

  defp has_conjugate_imaginary_pair?(eigenvalues) do
    epsilon = 1.0e-10

    imaginary_evs =
      Enum.filter(eigenvalues, fn ev ->
        abs(ev.real) < epsilon and abs(ev.imaginary) > epsilon
      end)

    case imaginary_evs do
      [e1, e2] -> abs(e1.imaginary + e2.imaginary) < epsilon
      _ -> false
    end
  end

  defp has_eigenvalue_at_minus_one?(eigenvalues) do
    epsilon = 1.0e-10

    Enum.any?(eigenvalues, fn ev ->
      abs(ev.real + 1.0) < epsilon and abs(ev.imaginary) < epsilon
    end)
  end

  defp extract_atom({:atom, atom}), do: atom
  defp extract_atom(atom) when is_atom(atom), do: atom
  defp extract_atom(_), do: nil

  defp check_individual_axioms(kb, detection_id) do
    axioms = [
      :signal_plurality,
      :time_decay,
      :provenance_mandatory,
      :unknown_valid
    ]

    Enum.map(axioms, fn axiom ->
      goal = {:compound, :axiom_compliant, [{:atom, detection_id}, {:atom, axiom}]}
      compliant = PrismaticLogicProlog.exists?(kb, goal)
      {axiom, compliant}
    end)
    |> Map.new()
  end
end
