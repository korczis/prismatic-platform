defmodule PrismaticCore.InvariantAnnotation do
  @moduledoc """
  Provides `@invariant` module attribute registration for formal enforcement.

  Modules that maintain critical state or enforce safety properties MUST declare
  their invariants using this annotation system. The `mix quality.invariant_metadata`
  task scans for modules that should have invariants but don't.

  ## Usage

      defmodule MyModule do
        use PrismaticCore.InvariantAnnotation

        invariant :state_consistency,
          level: :L1,
          description: "GenServer state must always contain required keys",
          verification: :test

        invariant :bounded_memory,
          level: :L2,
          description: "ETS table size must not exceed configured limit",
          verification: :metric
      end

  ## Invariant Levels

    - `:L0` — Existential: violation halts system evolution (KILL_SWITCH)
    - `:L1` — Epistemic: violation blocks the change (BLOCK)
    - `:L2` — Evolutionary: violation pauses evolution (PAUSE)

  ## Verification Methods

    - `:test` — Verified by ExUnit tests
    - `:metric` — Verified by telemetry/runtime metrics
    - `:proof` — Verified by Lean4/Prolog formal proof
    - `:compile` — Verified at compile time
    - `:audit_check` — Verified by manual audit
  """

  @type invariant_level :: :L0 | :L1 | :L2

  @type verification_method :: :test | :metric | :proof | :compile | :audit_check

  @type invariant_entry :: %{
          name: atom(),
          level: invariant_level(),
          description: String.t(),
          verification: verification_method(),
          module: module()
        }

  defmacro __using__(_opts) do
    quote do
      Module.register_attribute(__MODULE__, :invariants, accumulate: true)
      @before_compile PrismaticCore.InvariantAnnotation
      import PrismaticCore.InvariantAnnotation, only: [invariant: 2]
    end
  end

  @doc """
  Declares an invariant for the current module.

  ## Parameters

    - `name` — Atom identifying this invariant
    - `opts` — Keyword list with `:level`, `:description`, and `:verification`
  """
  defmacro invariant(name, opts) do
    quote do
      @invariants {unquote(name), unquote(opts)}
    end
  end

  defmacro __before_compile__(env) do
    invariants = Module.get_attribute(env.module, :invariants) || []

    entries =
      Enum.map(invariants, fn {name, opts} ->
        %{
          name: name,
          level: Keyword.get(opts, :level, :L2),
          description: Keyword.get(opts, :description, ""),
          verification: Keyword.get(opts, :verification, :test),
          module: env.module
        }
      end)

    quote do
      @doc false
      @spec __invariants__() :: [PrismaticCore.InvariantAnnotation.invariant_entry()]
      def __invariants__, do: unquote(Macro.escape(entries))
    end
  end

  @doc """
  Extracts invariants from a compiled module.

  Returns `{:ok, list}` if the module exports `__invariants__/0`,
  or `{:error, :no_invariants}` if the module has no declared invariants.
  """
  @spec get_invariants(module()) :: {:ok, [invariant_entry()]} | {:error, :no_invariants}
  def get_invariants(module) do
    if function_exported?(module, :__invariants__, 0) do
      {:ok, module.__invariants__()}
    else
      {:error, :no_invariants}
    end
  end
end
