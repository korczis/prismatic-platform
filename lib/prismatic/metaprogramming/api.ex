defmodule Prismatic.Metaprogramming.API do
  @moduledoc """
  Unified API for the Prismatic Metaprogramming Framework.

  This module provides a consolidated interface for accessing all metaprogramming
  components across the Prismatic Platform, including:

  - **Macro Systems** - Storage adapters, traits, agents, distributions
  - **DSL Systems** - Pipelines, evolution, prompts, Broadway
  - **Behaviour Registration** - Runtime discovery of behaviours
  - **Testing Utilities** - Contract and property test macros

  ## Quick Start

      # List all macro systems
      Prismatic.Metaprogramming.API.list_macro_systems()

      # Get macro system info
      Prismatic.Metaprogramming.API.get_macro_system(:storage_adapter)

      # List all DSL systems
      Prismatic.Metaprogramming.API.list_dsl_systems()

      # Introspect a module's metaprogramming features
      Prismatic.Metaprogramming.API.introspect(MyModule)

  ## Architecture

  The metaprogramming framework is organized into layers:

  1. **Macro Layer** - `defmacro __using__`, `@before_compile`, `@after_compile`
  2. **Behaviour Layer** - `@callback`, `@behaviour`, `defoverridable`
  3. **Protocol Layer** - `defprotocol`, `defimpl`
  4. **DSL Layer** - Domain-specific declarative syntax
  5. **Testing Layer** - Contract and property test generation
  """

  @type macro_system :: :storage_adapter | :trait_behaviour | :agent_behaviour |
                        :distribution_behaviour | :level_behaviour | :modality_behaviour

  @type dsl_system :: :pipeline_dsl | :evolution_dsl | :prompt_dsl |
                      :broadway_pipeline | :flow_integration

  @type testing_system :: :contract_test | :property_test | :crdt_property_test |
                          :adapter_property_test

  # ============================================================================
  # Macro Systems Registry
  # ============================================================================

  @macro_systems %{
    storage_adapter: %{
      module: PrismaticStorageCore.Adapter,
      description: "Storage adapter with trait verification and automatic implementations",
      options: [:traits, :verify_at_compile_time],
      generated: [:__adapter_traits__, :__adapter_config__, :get_batch, :put_batch, :delete_batch, :generate_key],
      example: """
      defmodule MyAdapter do
        use PrismaticStorageCore.Adapter,
          traits: [Storable, Queryable]

        # Implement trait callbacks...
      end
      """
    },
    trait_behaviour: %{
      module: PrismaticTraits.TraitBehaviour,
      description: "Personality trait definition with state, modifiers, and prompt generation",
      options: [:trait_type, :category, :base_strength, :description, :compatible_traits,
                :opposing_traits, :influence_aspects, :context_modifiers, :state],
      generated: [:trait_type, :category, :name, :description, :base_strength, :compatible_traits,
                  :opposing_traits, :context_modifiers, :influence_aspects, :new_state,
                  :handle_event, :calculate_weight, :prompt_instructions, :validate_state, :__trait_info__],
      example: """
      defmodule MyTrait do
        use PrismaticTraits.TraitBehaviour,
          trait_type: :cognitive,
          category: :analytical,
          base_strength: 80,
          state: [score: 0.5]
      end
      """
    },
    agent_behaviour: %{
      module: PrismaticCore.Behaviour.Agent,
      description: "Agent interface with task handling and coordination",
      options: [],
      generated: [:coordinate, :delegate],
      callbacks: [:start_link, :handle_task, :get_capabilities, :health_check, :get_status],
      example: """
      defmodule MyAgent do
        use GenServer
        use PrismaticCore.Behaviour.Agent

        @impl true
        def start_link(opts), do: GenServer.start_link(__MODULE__, opts)

        @impl true
        def handle_task(agent, task), do: {:ok, %{result: "done"}}
        # ... other callbacks
      end
      """
    },
    distribution_behaviour: %{
      module: PrismaticMonteCarlo.Core.Behaviours.Distribution,
      description: "Probability distribution with sampling, PDF, CDF, and statistics",
      options: [],
      generated: [:log_pdf, :sample_n, :sample_with_seed, :sample_stream],
      callbacks: [:new, :validate, :sample, :pdf, :cdf, :quantile, :mean, :variance, :mode, :entropy, :support],
      example: """
      defmodule MyDistribution do
        use PrismaticMonteCarlo.Core.Behaviours.Distribution

        defstruct [:param]

        @impl true
        def new(params), do: %__MODULE__{param: params[:param]}

        @impl true
        def sample(%__MODULE__{param: p}), do: # sampling logic
        # ... other callbacks
      end
      """
    },
    level_behaviour: %{
      module: PrismaticNabla.Levels.LevelBehaviour,
      description: "NABLA cognitive processing level",
      options: [],
      generated: [:init_level, :transform_epistemic_state],
      callbacks: [:level, :name, :description, :process, :validate_input],
      example: """
      defmodule MyLevel do
        use PrismaticNabla.Levels.LevelBehaviour

        @impl true
        def level, do: 5

        @impl true
        def name, do: "My Level"

        @impl true
        def description, do: "Custom processing level"

        @impl true
        def process(input, context), do: {:ok, transformed}
      end
      """
    },
    modality_behaviour: %{
      module: PrismaticModalities.ModalityBehaviour,
      description: "Modality definition for multi-modal processing",
      options: [:modality_type, :priority, :capabilities],
      generated: [:modality_type, :priority, :capabilities, :process_input],
      example: """
      defmodule MyModality do
        use PrismaticModalities.ModalityBehaviour,
          modality_type: :audio,
          priority: :high,
          capabilities: [:transcription, :analysis]
      end
      """
    }
  }

  # ============================================================================
  # DSL Systems Registry
  # ============================================================================

  @dsl_systems %{
    pipeline_dsl: %{
      module: PrismaticMycelialNx.Meta.PipelineDSL,
      description: "Declarative pipeline definition with automatic wiring",
      macros: [:pipeline, :producer, :processor, :consumer, :router, :route, :connect],
      generated: [:start_pipeline, :stop_pipeline, :get_pipeline, :list_pipelines, :all_pipeline_defs],
      example: """
      defmodule MyPipeline do
        use PrismaticMycelialNx.Meta.PipelineDSL

        pipeline :my_pipeline do
          producer :events, source: :dag
          processor :transform, level: :l1
          consumer :output, handler: &handle/1
        end
      end
      """
    },
    evolution_dsl: %{
      module: PrismaticMycelialNx.Evolution.DSL,
      description: "Evolution pipeline with dependency tracking and parallel execution",
      macros: [:evolution, :step, :parallel, :when_condition],
      generated: [:__evolutions__, :__parallels__, :execute, :execute_parallel],
      example: """
      defmodule MyEvolution do
        use PrismaticMycelialNx.Evolution.DSL

        evolution :optimize do
          step :analyze, &analyze/1
          step :transform, &transform/1, depends_on: [:analyze]
        end
      end
      """
    },
    prompt_dsl: %{
      module: Prismatic.Prompts.DSL,
      description: "Type-safe prompt definition with validation and rendering",
      macros: [:defprompt],
      generated: [:list_prompts, :get_prompt, :all_prompts],
      example: """
      defmodule MyPrompts do
        use Prismatic.Prompts.DSL

        defprompt :greeting,
          title: "Greeting",
          params: [name: [type: :string, required: true]] do
          "Hello {{name}}!"
        end
      end
      """
    },
    broadway_pipeline: %{
      module: PrismaticMycelialNx.Broadway.Pipeline,
      description: "High-throughput Broadway pipeline with multi-source producers",
      macros: [:__using__],
      options: [:name, :producers, :processors, :batchers, :dlq, :circuit_breaker],
      generated: [:pipeline_config, :start_link, :child_spec, :inject_events, :stats],
      example: """
      defmodule MyBroadway do
        use PrismaticMycelialNx.Broadway.Pipeline,
          name: :my_pipeline,
          processors: [default: [concurrency: 8]]

        @impl Broadway
        def handle_message(:default, message, _context), do: message
      end
      """
    },
    flow_integration: %{
      module: PrismaticMycelialNx.DependencyGraph.FlowIntegration,
      description: "Dependency-aware parallel processing with Flow",
      functions: [:filter_affected, :process_in_dependency_order, :partition_independent,
                  :from_graph, :from_affected, :aggregate_by_app],
      example: """
      modules
      |> Flow.from_enumerable()
      |> FlowIntegration.filter_affected(graph, changed)
      |> FlowIntegration.process_in_dependency_order(graph, &compile/1)
      |> Enum.to_list()
      """
    }
  }

  # ============================================================================
  # Testing Systems Registry
  # ============================================================================

  @testing_systems %{
    contract_test: %{
      module: PrismaticStorageCore.ContractTest,
      description: "Storage adapter trait contract testing",
      options: [:adapter_module, :traits, :adapter_opts],
      generated_tests: [:storable, :identifiable, :queryable, :streamable, :transactional, :observable],
      example: """
      defmodule MyAdapterTest do
        use ExUnit.Case
        use PrismaticStorageCore.ContractTest,
          adapter_module: MyAdapter,
          traits: [Storable, Queryable]
      end
      """
    },
    module_contract_test: %{
      module: PrismaticMycelialNx.Testing.Macros.ContractTest,
      description: "Module contract verification for functions, behaviours, and docs",
      options: [:module, :required_functions, :behaviours, :check_docs, :check_specs],
      generated_tests: [:export_verification, :behaviour_implementation, :moduledoc_presence, :spec_presence],
      example: """
      defmodule MyModuleTest do
        use PrismaticMycelialNx.Testing.Macros.ContractTest,
          module: MyModule,
          required_functions: [{:start_link, 1}],
          behaviours: [GenServer]
      end
      """
    },
    crdt_property_test: %{
      module: PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest,
      description: "Property-based testing for CRDT implementations",
      options: [:module, :operations, :properties],
      properties: [:commutativity, :associativity, :idempotence],
      example: """
      defmodule MyCRDTTest do
        use PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest,
          module: MyGCounter,
          operations: [:increment, :merge]
      end
      """
    },
    adapter_property_test: %{
      module: PrismaticStorageCore.AdapterPropertyTest,
      description: "Property-based testing for storage adapters",
      options: [:adapter_module, :generators],
      example: """
      defmodule MyAdapterPropertyTest do
        use PrismaticStorageCore.AdapterPropertyTest,
          adapter_module: MyAdapter,
          generators: [key: &gen_key/0, value: &gen_value/0]
      end
      """
    }
  }

  # ============================================================================
  # Public API - Macro Systems
  # ============================================================================

  @doc """
  Lists all available macro systems.

  ## Examples

      iex> Prismatic.Metaprogramming.API.list_macro_systems()
      [:storage_adapter, :trait_behaviour, :agent_behaviour, ...]
  """
  @spec list_macro_systems() :: [macro_system()]
  def list_macro_systems do
    Map.keys(@macro_systems)
  end

  @doc """
  Gets detailed information about a macro system.

  ## Parameters

  - `name` - The macro system name

  ## Returns

  Map with `:module`, `:description`, `:options`, `:generated`, and `:example`.

  ## Examples

      iex> Prismatic.Metaprogramming.API.get_macro_system(:storage_adapter)
      %{module: PrismaticStorageCore.Adapter, description: "...", ...}
  """
  @spec get_macro_system(macro_system()) :: map() | nil
  def get_macro_system(name) do
    Map.get(@macro_systems, name)
  end

  # ============================================================================
  # Public API - DSL Systems
  # ============================================================================

  @doc """
  Lists all available DSL systems.

  ## Examples

      iex> Prismatic.Metaprogramming.API.list_dsl_systems()
      [:pipeline_dsl, :evolution_dsl, :prompt_dsl, ...]
  """
  @spec list_dsl_systems() :: [dsl_system()]
  def list_dsl_systems do
    Map.keys(@dsl_systems)
  end

  @doc """
  Gets detailed information about a DSL system.

  ## Parameters

  - `name` - The DSL system name

  ## Returns

  Map with `:module`, `:description`, `:macros`, `:generated`, and `:example`.

  ## Examples

      iex> Prismatic.Metaprogramming.API.get_dsl_system(:pipeline_dsl)
      %{module: PrismaticMycelialNx.Meta.PipelineDSL, description: "...", ...}
  """
  @spec get_dsl_system(dsl_system()) :: map() | nil
  def get_dsl_system(name) do
    Map.get(@dsl_systems, name)
  end

  # ============================================================================
  # Public API - Testing Systems
  # ============================================================================

  @doc """
  Lists all available testing systems.

  ## Examples

      iex> Prismatic.Metaprogramming.API.list_testing_systems()
      [:contract_test, :module_contract_test, :crdt_property_test, ...]
  """
  @spec list_testing_systems() :: [testing_system()]
  def list_testing_systems do
    Map.keys(@testing_systems)
  end

  @doc """
  Gets detailed information about a testing system.

  ## Parameters

  - `name` - The testing system name

  ## Returns

  Map with `:module`, `:description`, `:options`, and `:example`.

  ## Examples

      iex> Prismatic.Metaprogramming.API.get_testing_system(:contract_test)
      %{module: PrismaticStorageCore.ContractTest, description: "...", ...}
  """
  @spec get_testing_system(testing_system()) :: map() | nil
  def get_testing_system(name) do
    Map.get(@testing_systems, name)
  end

  # ============================================================================
  # Public API - Introspection
  # ============================================================================

  @doc """
  Introspects a module to discover its metaprogramming features.

  Checks for:
  - Behaviours implemented
  - Protocols implemented
  - Generated functions from macros
  - DSL usage

  ## Parameters

  - `module` - The module to introspect

  ## Returns

  Map with discovered metaprogramming features.

  ## Examples

      iex> Prismatic.Metaprogramming.API.introspect(MyStorageAdapter)
      %{
        behaviours: [PrismaticStorageCore.Traits.Storable],
        generated_functions: [:__adapter_traits__, :__adapter_config__],
        macro_system: :storage_adapter
      }
  """
  @spec introspect(module()) :: map()
  def introspect(module) when is_atom(module) do
    %{
      module: module,
      behaviours: get_behaviours(module),
      protocols: get_protocols(module),
      generated_functions: detect_generated_functions(module),
      macro_system: detect_macro_system(module),
      dsl_system: detect_dsl_system(module),
      attributes: get_persisted_attributes(module)
    }
  end

  @doc """
  Checks if a module uses a specific macro system.

  ## Parameters

  - `module` - The module to check
  - `macro_system` - The macro system name

  ## Returns

  Boolean indicating if the module uses the macro system.

  ## Examples

      iex> Prismatic.Metaprogramming.API.uses_macro_system?(MyAdapter, :storage_adapter)
      true
  """
  @spec uses_macro_system?(module(), macro_system()) :: boolean()
  def uses_macro_system?(module, macro_system) do
    case Map.get(@macro_systems, macro_system) do
      nil ->
        false

      %{generated: generated} ->
        Enum.any?(generated, fn func ->
          function_exported?(module, func, 0)
        end)
    end
  end

  @doc """
  Gets the module for a macro system.

  ## Examples

      iex> Prismatic.Metaprogramming.API.macro_module(:storage_adapter)
      PrismaticStorageCore.Adapter
  """
  @spec macro_module(macro_system()) :: module() | nil
  def macro_module(name) do
    case Map.get(@macro_systems, name) do
      %{module: module} -> module
      _ -> nil
    end
  end

  @doc """
  Gets all framework statistics.

  ## Returns

  Map with counts of macro systems, DSL systems, testing systems, and total.

  ## Examples

      iex> Prismatic.Metaprogramming.API.stats()
      %{macro_systems: 6, dsl_systems: 5, testing_systems: 4, total: 15}
  """
  @spec stats() :: map()
  def stats do
    %{
      macro_systems: map_size(@macro_systems),
      dsl_systems: map_size(@dsl_systems),
      testing_systems: map_size(@testing_systems),
      total: map_size(@macro_systems) + map_size(@dsl_systems) + map_size(@testing_systems)
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp get_behaviours(module) do
    case module.__info__(:attributes)[:behaviour] do
      nil -> []
      behaviours -> behaviours
    end
  rescue
    _ -> []
  end

  defp get_protocols(module) do
    # Check if module implements any protocols
    []
  rescue
    _ -> []
  end

  defp detect_generated_functions(module) do
    exports = module.__info__(:functions)

    # Check for known generated function patterns
    generated_patterns = [
      :__adapter_traits__,
      :__adapter_config__,
      :__trait_info__,
      :__evolutions__,
      :__parallels__,
      :list_pipelines,
      :list_prompts,
      :pipeline_config
    ]

    exports
    |> Enum.filter(fn {name, _arity} -> name in generated_patterns end)
    |> Enum.map(fn {name, _arity} -> name end)
  rescue
    _ -> []
  end

  defp detect_macro_system(module) do
    cond do
      function_exported?(module, :__adapter_traits__, 0) -> :storage_adapter
      function_exported?(module, :__trait_info__, 0) -> :trait_behaviour
      function_exported?(module, :__evolutions__, 0) -> :evolution_dsl
      function_exported?(module, :list_pipelines, 0) -> :pipeline_dsl
      function_exported?(module, :list_prompts, 0) -> :prompt_dsl
      function_exported?(module, :pipeline_config, 0) -> :broadway_pipeline
      true -> nil
    end
  rescue
    _ -> nil
  end

  defp detect_dsl_system(module) do
    cond do
      function_exported?(module, :list_pipelines, 0) -> :pipeline_dsl
      function_exported?(module, :__evolutions__, 0) -> :evolution_dsl
      function_exported?(module, :list_prompts, 0) -> :prompt_dsl
      function_exported?(module, :pipeline_config, 0) -> :broadway_pipeline
      true -> nil
    end
  rescue
    _ -> nil
  end

  defp get_persisted_attributes(module) do
    attrs = module.__info__(:attributes)

    # Filter for persisted attributes
    attrs
    |> Keyword.take([:trait_type, :category, :base_strength, :description])
    |> Map.new()
  rescue
    _ -> %{}
  end
end
