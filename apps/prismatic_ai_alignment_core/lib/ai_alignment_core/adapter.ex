defmodule PrismaticAiAlignmentCore.Adapter do
  @moduledoc """
  Adapter macro for implementing alignment adapters with trait verification.

  This module provides a macro that can be used to implement alignment adapters
  with compile-time trait verification. Following the `PrismaticStorageCore.Adapter`
  pattern, it injects `@behaviour` declarations and verifies required callbacks
  are implemented at compile time.

  ## Usage

      defmodule MyAlignmentAdapter do
        use PrismaticAiAlignmentCore.Adapter,
          traits: [
            PrismaticAiAlignmentCore.Traits.Alignable,
            PrismaticAiAlignmentCore.Traits.SafetyCheckable
          ]

        defstruct [:config, :state]

        # Required Alignable callbacks
        def assess_alignment(_adapter, _subject, _opts), do: {:ok, %{score: 0.9}}
        def enforce_alignment(_adapter, _subject, _opts), do: {:ok, :enforced}

        # Required SafetyCheckable callbacks
        def check_safety(_adapter, _subject, _opts), do: {:ok, %{safe: true}}
        def register_constraint(_adapter, _spec, _opts), do: {:ok, :registered}
        def halt_on_violation(_adapter, _violation, _opts), do: :ok
      end

  ## Compile-time Verification

  The macro verifies at compile time that all required trait callbacks
  are implemented. Missing implementations result in compilation errors.
  Optional callbacks (marked with `@optional_callbacks`) are not enforced.

  ## Options

  - `:traits` - List of trait modules this adapter implements (required)
  - `:verify_at_compile_time` - Whether to verify traits at compile time (default: true)

  ## Examples

      iex> defmodule ExampleAlignmentAdapter do
      ...>   use PrismaticAiAlignmentCore.Adapter,
      ...>     traits: [PrismaticAiAlignmentCore.Traits.Alignable]
      ...>
      ...>   defstruct [:config]
      ...>
      ...>   def assess_alignment(_adapter, _subject, _opts) do
      ...>     {:ok, %{score: 0.95, confidence: 0.87}}
      ...>   end
      ...>
      ...>   def enforce_alignment(_adapter, _subject, _opts) do
      ...>     {:ok, :enforced}
      ...>   end
      ...> end
      iex> adapter = %ExampleAlignmentAdapter{config: %{}}
      iex> is_struct(adapter, ExampleAlignmentAdapter)
      true

  """

  @doc """
  Use this macro to implement an alignment adapter.

  Injects `@behaviour` declarations for each specified trait and optionally
  verifies implementations at compile time.
  """
  defmacro __using__(opts) do
    traits = Keyword.get(opts, :traits, [])
    verify_at_compile_time = Keyword.get(opts, :verify_at_compile_time, true)

    quote do
      # Inject @behaviour for each trait
      unquote_splicing(
        for trait <- traits do
          quote do
            @behaviour unquote(trait)
          end
        end
      )

      # Verify traits at compile time if requested
      if unquote(verify_at_compile_time) do
        @after_compile {PrismaticAiAlignmentCore.Adapter, :verify_implementation}
      end

      # Store trait information for runtime access
      @spec __adapter_traits__() :: [module()]
      def __adapter_traits__, do: unquote(traits)

      @spec __adapter_config__() :: keyword()
      def __adapter_config__, do: unquote(opts)
    end
  end

  @doc """
  Verifies that a module implements all required callbacks for its declared traits.

  Called automatically by `@after_compile` when `verify_at_compile_time: true`.
  """
  @spec verify_implementation(Macro.Env.t(), binary()) :: :ok
  def verify_implementation(env, _bytecode) do
    module = env.module
    traits = apply(module, :__adapter_traits__, [])

    for trait <- traits do
      verify_trait_implementation(module, trait)
    end

    :ok
  end

  # Required callbacks per trait (excludes @optional_callbacks)
  @trait_required_callbacks %{
    PrismaticAiAlignmentCore.Traits.Alignable => [
      {:assess_alignment, 3},
      {:enforce_alignment, 3}
    ],
    PrismaticAiAlignmentCore.Traits.ValueAssessable => [
      {:define_value_system, 3},
      {:assess_values, 3}
    ],
    PrismaticAiAlignmentCore.Traits.SafetyCheckable => [
      {:check_safety, 3},
      {:register_constraint, 3},
      {:halt_on_violation, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Interpretable => [
      {:explain, 3},
      {:feature_importance, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Transparent => [
      {:track_provenance, 3},
      {:generate_report, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Measurable => [
      {:define_metric, 3},
      {:compute_metric, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Evolvable => [
      {:track_evolution, 3},
      {:detect_drift, 3},
      {:checkpoint, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Verifiable => [
      {:verify_property, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Mycelializable => [
      {:create_knowledge_state, 3},
      {:propagate_knowledge, 3},
      {:merge_knowledge, 4}
    ],
    PrismaticAiAlignmentCore.Traits.EpistemicAware => [
      {:enforce_axioms, 3},
      {:trinity_gate_validate, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Observable => [
      {:subscribe, 3},
      {:emit_event, 3}
    ],
    PrismaticAiAlignmentCore.Traits.Configurable => [
      {:configure, 3},
      {:get_config, 1}
    ]
  }

  @spec verify_trait_implementation(module(), module()) :: :ok
  defp verify_trait_implementation(module, trait) do
    required = Map.get(@trait_required_callbacks, trait, [])
    verify_callbacks(module, required, trait)
  end

  @spec verify_callbacks(module(), [{atom(), non_neg_integer()}], module()) :: :ok
  defp verify_callbacks(module, callbacks, trait) do
    for {function, arity} <- callbacks do
      unless Module.defines?(module, {function, arity}) do
        raise CompileError,
          description:
            "#{inspect(module)} must implement #{function}/#{arity} " <>
              "for trait #{inspect(trait)}"
      end
    end

    :ok
  end
end
