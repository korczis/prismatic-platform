defmodule Prismatic.Specialists.ElixirCoreSpecialist do
  @moduledoc """
  Elixir Core Specialist - ARCHER-SUPREME Mission Phase 1

  This specialist analyzes the current Node schema and designs extensions
  for temporal decay optimization, priority-based reasoning, and persistence
  management within the epistemic graph architecture.

  ## Mission Objectives

  - Analyze current Node schema structure and constraints
  - Design schema extensions for temporal decay tracking
  - Implement priority scoring mechanisms
  - Add persistence flags and reinforcement tracking
  - Ensure backward compatibility and migration safety

  ## Schema Extensions Analysis

  Current Node schema fields:
  - `id` - UUID identifier (auto-generated)
  - `type` - Node classification
  - `content` - Serializable term containing node data
  - `confidence` - Certainty level (0.0-1.0)
  - `entropy` - Uncertainty/disorder level (0.0-1.0)
  - `source` - Source agent/system identifier
  - `context` - Reference to case/session
  - `timestamp` - UTC datetime of creation
  - `provenance` - List of source/weight/description tuples
  - `revision` - Integer version counter
  - `metadata` - Additional flexible metadata map

  Required Extensions:
  - `last_reinforced_at` - UTC datetime of last reinforcement
  - `half_life_s` - Node-specific half-life in seconds
  - `priority_score` - Calculated priority for reasoning queue
  - `persistent` - Flag to prevent expiration below confidence threshold
  """

  alias Prismatic.Mycelium.EpistemicGraph.Node
  require Logger

  @type schema_analysis :: %{
          current_fields: [atom()],
          proposed_extensions: [schema_extension()],
          migration_strategy: migration_plan(),
          compatibility_assessment: compatibility_report()
        }

  @type schema_extension :: %{
          field_name: atom(),
          field_type: atom(),
          default_value: any(),
          nullable: boolean(),
          constraints: [constraint()],
          purpose: String.t(),
          impact_assessment: String.t()
        }

  @type constraint :: %{
          type: :check | :unique | :foreign_key | :not_null,
          definition: String.t(),
          rationale: String.t()
        }

  @type migration_plan :: %{
          migration_type: :additive | :transformative,
          rollback_strategy: String.t(),
          data_migration_required: boolean(),
          performance_impact: :low | :medium | :high,
          estimated_downtime_ms: non_neg_integer()
        }

  @type compatibility_report :: %{
          breaking_changes: [String.t()],
          deprecation_warnings: [String.t()],
          upgrade_requirements: [String.t()],
          test_coverage_impact: String.t()
        }

  ## Public API

  @doc """
  Performs comprehensive analysis of current Node schema and proposed extensions.
  """
  @spec analyze_schema() :: {:ok, schema_analysis()} | {:error, term()}
  def analyze_schema do
    Logger.info("[ElixirCoreSpecialist] Beginning Node schema analysis...")

    try do
      current_analysis = analyze_current_schema()
      extensions = design_schema_extensions()
      migration_plan = create_migration_strategy(extensions)
      compatibility = assess_compatibility(extensions)

      analysis = %{
        current_fields: current_analysis.fields,
        proposed_extensions: extensions,
        migration_strategy: migration_plan,
        compatibility_assessment: compatibility
      }

      Logger.info("[ElixirCoreSpecialist] Schema analysis complete - #{length(extensions)} extensions proposed")
      {:ok, analysis}
    rescue
      error ->
        Logger.error("[ElixirCoreSpecialist] Schema analysis failed: #{inspect(error)}")
        {:error, {:analysis_failed, error}}
    end
  end

  @doc """
  Generates the extended Node module with new temporal decay fields.
  """
  @spec generate_extended_node_module(schema_analysis()) :: {:ok, String.t()} | {:error, term()}
  def generate_extended_node_module(%{proposed_extensions: extensions}) do
    try do
      extended_module = build_extended_module(extensions)
      Logger.info("[ElixirCoreSpecialist] Extended Node module generated successfully")
      {:ok, extended_module}
    rescue
      error ->
        Logger.error("[ElixirCoreSpecialist] Module generation failed: #{inspect(error)}")
        {:error, {:generation_failed, error}}
    end
  end

  @doc """
  Creates priority scoring algorithm implementation.
  """
  @spec create_priority_engine() :: {:ok, String.t()} | {:error, term()}
  def create_priority_engine do
    try do
      priority_module = build_priority_engine()
      Logger.info("[ElixirCoreSpecialist] Priority engine implementation created")
      {:ok, priority_module}
    rescue
      error ->
        Logger.error("[ElixirCoreSpecialist] Priority engine creation failed: #{inspect(error)}")
        {:error, {:priority_engine_failed, error}}
    end
  end

  @doc """
  Validates proposed schema extensions against existing codebase.
  """
  @spec validate_extensions([schema_extension()]) :: {:ok, [String.t()]} | {:error, term()}
  def validate_extensions(extensions) do
    try do
      validation_results = Enum.map(extensions, &validate_single_extension/1)
      errors = Enum.filter(validation_results, &match?({:error, _}, &1))

      if Enum.empty?(errors) do
        success_messages = Enum.map(validation_results, fn {:ok, msg} -> msg end)
        Logger.info("[ElixirCoreSpecialist] All #{length(extensions)} extensions validated successfully")
        {:ok, success_messages}
      else
        error_details = Enum.map(errors, fn {:error, msg} -> msg end)
        Logger.error("[ElixirCoreSpecialist] Validation failed: #{inspect(error_details)}")
        {:error, {:validation_failed, error_details}}
      end
    rescue
      error ->
        Logger.error("[ElixirCoreSpecialist] Extension validation crashed: #{inspect(error)}")
        {:error, {:validation_crashed, error}}
    end
  end

  ## Private Implementation

  defp analyze_current_schema do
    # Analyze the existing Node schema structure
    %{
      fields: [
        :id, :type, :content, :confidence, :entropy, :source,
        :context, :timestamp, :provenance, :revision, :metadata
      ],
      constraints: [
        %{type: :check, field: :confidence, rule: "confidence >= 0.0 AND confidence <= 1.0"},
        %{type: :check, field: :entropy, rule: "entropy >= 0.0 AND entropy <= 1.0"},
        %{type: :not_null, field: :id},
        %{type: :not_null, field: :type},
        %{type: :not_null, field: :content},
        %{type: :not_null, field: :timestamp}
      ],
      indexes: [:id, :type, :source, :context, :timestamp],
      current_storage: [:memory_store, :kuzu_store]
    }
  end

  defp design_schema_extensions do
    [
      %{
        field_name: :last_reinforced_at,
        field_type: :utc_datetime_usec,
        default_value: nil,
        nullable: true,
        constraints: [],
        purpose: "Track when node confidence was last reinforced to calculate decay accurately",
        impact_assessment: "Enables precise temporal decay calculations with reinforcement reset capability"
      },
      %{
        field_name: :half_life_s,
        field_type: :integer,
        default_value: 604800,  # 7 days in seconds
        nullable: false,
        constraints: [
          %{
            type: :check,
            definition: "half_life_s > 0 AND half_life_s <= 31536000",  # Max 1 year
            rationale: "Half-life must be positive and reasonable (max 1 year)"
          }
        ],
        purpose: "Node-specific half-life for confidence decay calculations",
        impact_assessment: "Allows fine-grained control over decay rates per node type and importance"
      },
      %{
        field_name: :priority_score,
        field_type: :float,
        default_value: 0.0,
        nullable: false,
        constraints: [
          %{
            type: :check,
            definition: "priority_score >= -1.0 AND priority_score <= 1.0",
            rationale: "Priority score normalized to [-1.0, 1.0] range for consistent ordering"
          }
        ],
        purpose: "Calculated priority for reasoning queue and scheduler tier assignment",
        impact_assessment: "Enables intelligent task prioritization and resource allocation"
      },
      %{
        field_name: :persistent,
        field_type: :boolean,
        default_value: false,
        nullable: false,
        constraints: [],
        purpose: "Flag to prevent node expiration below confidence threshold",
        impact_assessment: "Protects critical knowledge from automatic garbage collection"
      }
    ]
  end

  defp create_migration_strategy(extensions) do
    %{
      migration_type: :additive,
      rollback_strategy: """
      All new fields are nullable or have defaults, allowing safe rollback by:
      1. Remove new field constraints
      2. Drop new columns in reverse order
      3. Update application code to ignore new fields
      4. No data loss during rollback process
      """,
      data_migration_required: true,
      data_migration_strategy: """
      1. Add new columns with defaults
      2. Backfill last_reinforced_at with timestamp for existing nodes
      3. Set appropriate half_life_s based on node type
      4. Calculate initial priority_score using existing confidence/entropy
      5. Mark critical nodes as persistent based on metadata flags
      """,
      performance_impact: :medium,
      estimated_downtime_ms: 0,  # Hot migration possible
      migration_phases: [
        "Phase 1: Add nullable columns",
        "Phase 2: Backfill existing data",
        "Phase 3: Add constraints and indexes",
        "Phase 4: Update application code",
        "Phase 5: Enable new features"
      ]
    }
  end

  defp assess_compatibility(extensions) do
    %{
      breaking_changes: [],  # All additive changes
      deprecation_warnings: [
        "Metadata-based persistence flags will be deprecated in favor of explicit persistent field",
        "Manual confidence updates should transition to reinforcement mechanism"
      ],
      upgrade_requirements: [
        "Update Node.new/3 calls to optionally specify new fields",
        "Modify existing confidence update calls to use reinforcement mechanism",
        "Add priority scoring to reasoning pipeline integration",
        "Update test fixtures to include new fields"
      ],
      test_coverage_impact: """
      New test coverage required for:
      - Schema validation with new fields
      - Temporal decay calculations with half_life_s
      - Priority score calculation algorithm
      - Reinforcement mechanism functionality
      - Persistence flag behavior during expiration
      Estimated additional test cases: ~25
      """
    }
  end

  defp validate_single_extension(%{field_name: field_name, field_type: field_type, constraints: constraints}) do
    # Validate field name doesn't conflict
    if field_name in [:id, :type, :content, :confidence, :entropy, :source, :context, :timestamp, :provenance, :revision, :metadata] do
      {:error, "Field #{field_name} conflicts with existing Node schema field"}
    else
      # Validate field type is supported by Ecto
      if field_type in [:string, :integer, :float, :boolean, :utc_datetime_usec, :map, :binary_id] do
        # Validate constraints are well-formed
        case validate_constraints(constraints) do
          :ok -> {:ok, "Extension #{field_name} (#{field_type}) validated successfully"}
          {:error, reason} -> {:error, "Extension #{field_name} constraint validation failed: #{reason}"}
        end
      else
        {:error, "Unsupported field type #{field_type} for field #{field_name}"}
      end
    end
  end

  defp validate_constraints(constraints) do
    Enum.reduce_while(constraints, :ok, fn constraint, _acc ->
      case constraint do
        %{type: type, definition: def} when type in [:check, :unique, :foreign_key, :not_null] and is_binary(def) ->
          {:cont, :ok}
        _ ->
          {:halt, {:error, "Invalid constraint format: #{inspect(constraint)}"}}
      end
    end)
  end

  defp build_extended_module(extensions) do
    field_definitions = Enum.map(extensions, &generate_field_definition/1)
    changeset_fields = Enum.map(extensions, &(&1.field_name))
    validation_functions = Enum.map(extensions, &generate_validation_function/1)

    """
    defmodule Prismatic.Mycelium.EpistemicGraph.EnhancedNode do
      @moduledoc \"\"\"
      Enhanced Epistemic Graph Node with Temporal Decay Extensions.

      This module extends the base Node with additional fields required for
      the ARCHER-SUPREME temporal decay optimization system:

      - Reinforcement tracking for decay reset
      - Node-specific half-life configuration
      - Priority scoring for reasoning queue
      - Persistence flags for critical knowledge protection
      \"\"\"

      use Ecto.Schema
      import Ecto.Changeset

      # Import base Node functionality
      alias Prismatic.Mycelium.EpistemicGraph.Node

      @type t :: %__MODULE__{
        # Base Node fields
        id: binary(),
        type: atom(),
        content: any(),
        confidence: float(),
        entropy: float(),
        source: atom() | nil,
        context: binary() | nil,
        timestamp: DateTime.t(),
        provenance: [{atom(), float(), binary()}],
        revision: non_neg_integer(),
        metadata: map(),
        # Extended fields for temporal decay
    #{Enum.map(extensions, fn ext -> "    #{ext.field_name}: #{type_to_typespec(ext.field_type)}" end) |> Enum.join(",\n")}
      }

      @valid_types [:belief, :observation, :action, :hypothesis, :generalization]

      @primary_key {:id, :binary_id, autogenerate: true}
      @derive {Jason.Encoder, only: [
        :id, :type, :content, :confidence, :entropy, :source, :context,
        :timestamp, :provenance, :revision, :metadata,
        #{Enum.map(changeset_fields, &":#{&1}") |> Enum.join(", ")}
      ]}

      embedded_schema do
        # Base fields
        field(:type, Ecto.Enum, values: @valid_types)
        field(:content, :map)
        field(:confidence, :float, default: 0.5)
        field(:entropy, :float, default: 0.5)
        field(:source, Ecto.Enum, values: [:system, :agent, :user, :external, :inference])
        field(:context, :string)
        field(:timestamp, :utc_datetime_usec)
        field(:provenance, {:array, :map}, default: [])
        field(:revision, :integer, default: 1)
        field(:metadata, :map, default: %{})

        # Extended fields
    #{Enum.map(field_definitions, &"    #{&1}") |> Enum.join("\n")}
      end

      @doc \"\"\"
      Creates a new enhanced node with temporal decay extensions.
      \"\"\"
      @spec new(atom(), any(), keyword()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
      def new(type, content, opts \\\\ []) do
        attrs =
          opts
          |> Keyword.put(:type, type)
          |> Keyword.put(:content, content)
          |> Keyword.put_new(:id, Ecto.UUID.generate())
          |> Keyword.put_new(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
          |> Keyword.put_new(:last_reinforced_at, DateTime.utc_now() |> DateTime.truncate(:second))
          |> set_default_half_life(type)
          |> Enum.into(%{})

        %__MODULE__{}
        |> changeset(attrs)
        |> apply_action(:insert)
      end

      @doc \"\"\"
      Reinforces a node, resetting its decay timer and optionally boosting confidence.
      \"\"\"
      @spec reinforce(t(), keyword()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
      def reinforce(%__MODULE__{} = node, opts \\\\ []) do
        confidence_boost = Keyword.get(opts, :confidence_boost, 0.0)
        new_confidence = min(1.0, node.confidence + confidence_boost)

        attrs = %{
          last_reinforced_at: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: new_confidence,
          revision: node.revision + 1
        }

        node
        |> changeset(attrs)
        |> apply_action(:update)
      end

      @doc \"\"\"
      Calculates current priority score based on multiple factors.
      \"\"\"
      @spec calculate_priority_score(t(), keyword()) :: float()
      def calculate_priority_score(%__MODULE__{} = node, opts \\\\ []) do
        # Priority formula: α*coherence_delta + β*(1/recency_s) + γ*impact + δ*urgency + ε*(elapsed/avg_cycle)
        alpha = Keyword.get(opts, :coherence_weight, 0.3)
        beta = Keyword.get(opts, :recency_weight, 0.2)
        gamma = Keyword.get(opts, :impact_weight, 0.2)
        delta = Keyword.get(opts, :urgency_weight, 0.2)
        epsilon = Keyword.get(opts, :aging_weight, 0.1)

        coherence_delta = calculate_coherence_delta(node)
        recency_factor = calculate_recency_factor(node)
        impact_score = calculate_impact_score(node)
        urgency_score = calculate_urgency_score(node)
        aging_factor = calculate_aging_factor(node, opts)

        priority = alpha * coherence_delta +
                  beta * recency_factor +
                  gamma * impact_score +
                  delta * urgency_score +
                  epsilon * aging_factor

        # Normalize to [-1.0, 1.0] range
        max(-1.0, min(1.0, priority))
      end

      @doc \"\"\"
      Enhanced changeset with validation for new temporal fields.
      \"\"\"
      @spec changeset(t(), map()) :: Ecto.Changeset.t()
      def changeset(node, attrs) do
        node
        |> cast(attrs, [
          :id, :type, :content, :confidence, :entropy, :source, :context,
          :timestamp, :provenance, :revision, :metadata,
          #{Enum.map(changeset_fields, &":#{&1}") |> Enum.join(", ")}
        ])
        |> validate_required([:id, :type, :content, :timestamp])
        |> validate_inclusion(:type, @valid_types)
        |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
        |> validate_number(:entropy, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
        |> validate_number(:revision, greater_than_or_equal_to: 1)
    #{Enum.map(validation_functions, &"    #{&1}") |> Enum.join("\n")}
        |> validate_provenance()
        |> validate_content()
      end

      ## Private Helper Functions

    #{generate_helper_functions()}
    end
    """
  end

  defp generate_field_definition(%{field_name: name, field_type: type, default_value: default, nullable: nullable}) do
    default_clause = if default != nil, do: ", default: #{inspect(default)}", else: ""
    "field(:#{name}, :#{type}#{default_clause})"
  end

  defp generate_validation_function(%{field_name: name, constraints: constraints}) do
    Enum.map(constraints, fn
      %{type: :check, definition: def} ->
        "|> validate_#{name}_constraints()"
      _ -> ""
    end)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n    ")
  end

  defp type_to_typespec(:string), do: "binary() | nil"
  defp type_to_typespec(:integer), do: "integer()"
  defp type_to_typespec(:float), do: "float()"
  defp type_to_typespec(:boolean), do: "boolean()"
  defp type_to_typespec(:utc_datetime_usec), do: "DateTime.t() | nil"
  defp type_to_typespec(_), do: "any()"

  defp generate_helper_functions do
    """
      defp set_default_half_life(opts, node_type) do
        default_half_life = case node_type do
          :observation -> 604800      # 7 days
          :belief -> 1_209_600        # 14 days
          :hypothesis -> 302_400      # 3.5 days
          :action -> 396_800          # 4.6 days
          :generalization -> 3_024_000 # 35 days
          _ -> 604800                 # Default 7 days
        end

        Keyword.put_new(opts, :half_life_s, default_half_life)
      end

      defp calculate_coherence_delta(%__MODULE__{confidence: conf, entropy: ent}) do
        # Higher confidence and lower entropy = higher coherence
        conf - ent
      end

      defp calculate_recency_factor(%__MODULE__{last_reinforced_at: nil, timestamp: ts}) do
        hours_ago = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), ts, :second) / 3600.0
        1.0 / max(1.0, hours_ago)
      end
      defp calculate_recency_factor(%__MODULE__{last_reinforced_at: reinforced}) do
        hours_ago = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), reinforced, :second) / 3600.0
        1.0 / max(1.0, hours_ago)
      end

      defp calculate_impact_score(%__MODULE__{provenance: prov}) when length(prov) > 0 do
        # More provenance entries = higher impact
        min(1.0, length(prov) / 5.0)
      end
      defp calculate_impact_score(_), do: 0.1

      defp calculate_urgency_score(%__MODULE__{confidence: conf}) when conf < 0.3, do: 0.8
      defp calculate_urgency_score(%__MODULE__{confidence: conf}) when conf < 0.6, do: 0.5
      defp calculate_urgency_score(_), do: 0.2

      defp calculate_aging_factor(%__MODULE__{timestamp: ts}, opts) do
        avg_cycle_s = Keyword.get(opts, :avg_cycle_seconds, 300)  # 5 min default
        elapsed_s = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), ts, :second)
        elapsed_s / avg_cycle_s
      end
    """
  end

  defp build_priority_engine do
    """
    defmodule Prismatic.Reasoning.PriorityEngine do
      @moduledoc \"\"\"
      Priority Engine for Epistemic Graph Reasoning - ARCHER-SUPREME Mission

      Implements multi-factor priority scoring for nodes in the reasoning queue:
      priority = α*coherence_delta + β*(1/recency_s) + γ*impact + δ*urgency + ε*(elapsed/avg_cycle)

      Features:
      - Dynamic weight adjustment based on system load
      - Starvation protection via temporal fairness
      - Priority queue with aging factor
      - AIAD 3-tier scheduler integration
      \"\"\"

      use GenServer
      require Logger

      alias Prismatic.Mycelium.EpistemicGraph.EnhancedNode

      @type priority_weights :: %{
        coherence_weight: float(),
        recency_weight: float(),
        impact_weight: float(),
        urgency_weight: float(),
        aging_weight: float()
      }

      @type priority_queue_entry :: %{
        node: EnhancedNode.t(),
        priority_score: float(),
        queued_at: DateTime.t(),
        tier: :critical | :normal | :background
      }

      @default_weights %{
        coherence_weight: 0.3,
        recency_weight: 0.2,
        impact_weight: 0.2,
        urgency_weight: 0.2,
        aging_weight: 0.1
      }

      defstruct [
        :priority_weights,
        :priority_queue,
        :queue_stats,
        :starvation_protection
      ]

      ## Public API

      @doc \"\"\"
      Starts the priority engine with configurable weights.
      \"\"\"
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(opts \\\\ []) do
        GenServer.start_link(__MODULE__, opts, name: __MODULE__)
      end

      @doc \"\"\"
      Calculates priority score for a node using current weights.
      \"\"\"
      @spec calculate_priority(EnhancedNode.t()) :: {:ok, float()} | {:error, term()}
      def calculate_priority(%EnhancedNode{} = node) do
        GenServer.call(__MODULE__, {:calculate_priority, node})
      end

      @doc \"\"\"
      Adds a node to the priority queue for processing.
      \"\"\"
      @spec enqueue_node(EnhancedNode.t()) :: {:ok, priority_queue_entry()} | {:error, term()}
      def enqueue_node(%EnhancedNode{} = node) do
        GenServer.call(__MODULE__, {:enqueue_node, node})
      end

      @doc \"\"\"
      Dequeues the highest priority node for processing.
      \"\"\"
      @spec dequeue_node() :: {:ok, priority_queue_entry()} | {:error, :empty_queue}
      def dequeue_node do
        GenServer.call(__MODULE__, :dequeue_node)
      end

      @doc \"\"\"
      Updates priority weights dynamically based on system performance.
      \"\"\"
      @spec update_weights(priority_weights()) :: :ok
      def update_weights(new_weights) do
        GenServer.cast(__MODULE__, {:update_weights, new_weights})
      end

      @doc \"\"\"
      Gets current priority queue statistics for monitoring.
      \"\"\"
      @spec get_queue_stats() :: map()
      def get_queue_stats do
        GenServer.call(__MODULE__, :get_queue_stats)
      end

      ## GenServer Implementation

      @impl true
      def init(opts) do
        weights = Keyword.get(opts, :weights, @default_weights)

        state = %__MODULE__{
          priority_weights: weights,
          priority_queue: :gb_trees.empty(),
          queue_stats: %{
            total_enqueued: 0,
            total_dequeued: 0,
            current_size: 0,
            average_wait_time_ms: 0.0
          },
          starvation_protection: %{
            enabled: true,
            max_wait_time_ms: 30_000,  # 30 seconds
            boost_factor: 0.1
          }
        }

        Logger.info("[PriorityEngine] Started with weights: #{inspect(weights)}")
        {:ok, state}
      end

      @impl true
      def handle_call({:calculate_priority, node}, _from, state) do
        try do
          priority = EnhancedNode.calculate_priority_score(node, Map.to_list(state.priority_weights))
          {:reply, {:ok, priority}, state}
        rescue
          error ->
            Logger.error("[PriorityEngine] Priority calculation failed: #{inspect(error)}")
            {:reply, {:error, {:calculation_failed, error}}, state}
        end
      end

      @impl true
      def handle_call({:enqueue_node, node}, _from, state) do
        case calculate_priority_with_aging(node, state) do
          {:ok, priority} ->
            tier = determine_tier(priority)
            queue_entry = %{
              node: node,
              priority_score: priority,
              queued_at: DateTime.utc_now() |> DateTime.truncate(:second),
              tier: tier
            }

            # Use negative priority for max-priority queue behavior
            new_queue = :gb_trees.insert({-priority, node.id, System.unique_integer()}, queue_entry, state.priority_queue)
            new_stats = update_enqueue_stats(state.queue_stats)

            new_state = %{state | priority_queue: new_queue, queue_stats: new_stats}

            Logger.debug("[PriorityEngine] Enqueued node #{node.id} with priority #{Float.round(priority, 3)} (#{tier})")
            {:reply, {:ok, queue_entry}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
      end

      @impl true
      def handle_call(:dequeue_node, _from, state) do
        case :gb_trees.is_empty(state.priority_queue) do
          true ->
            {:reply, {:error, :empty_queue}, state}

          false ->
            {{key, entry}, new_queue} = :gb_trees.take_largest(state.priority_queue)
            new_stats = update_dequeue_stats(state.queue_stats, entry.queued_at)

            new_state = %{state | priority_queue: new_queue, queue_stats: new_stats}

            Logger.debug("[PriorityEngine] Dequeued node #{entry.node.id} (#{entry.tier})")
            {:reply, {:ok, entry}, new_state}
        end
      end

      @impl true
      def handle_call(:get_queue_stats, _from, state) do
        current_stats = %{
          state.queue_stats |
          current_size: :gb_trees.size(state.priority_queue)
        }
        {:reply, current_stats, %{state | queue_stats: current_stats}}
      end

      @impl true
      def handle_cast({:update_weights, new_weights}, state) do
        merged_weights = Map.merge(state.priority_weights, new_weights)
        Logger.info("[PriorityEngine] Updated weights: #{inspect(merged_weights)}")
        {:noreply, %{state | priority_weights: merged_weights}}
      end

      ## Private Functions

      defp calculate_priority_with_aging(node, state) do
        base_priority = EnhancedNode.calculate_priority_score(node, Map.to_list(state.priority_weights))

        # Apply starvation protection boost if enabled
        if state.starvation_protection.enabled do
          {:ok, apply_starvation_boost(base_priority, node, state)}
        else
          {:
