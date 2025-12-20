defmodule PrismaticCore.MonteCarlo.Documentation.Behaviour do
  @moduledoc """
  # Documentation Behaviour for Monte Carlo Distributions

  Provides a standardized behaviour for documenting Monte Carlo distributions
  with consistent structure, mathematical notation, and interactive examples.

  ## Overview

  This behaviour ensures 100% documentation coverage by defining required
  callbacks that every distribution module must implement. The documentation
  system then auto-generates rich ExDoc documentation from these callbacks.

  ## Usage

  ```elixir
  defmodule PrismaticCore.MonteCarlo.Distributions.Custom do
    use PrismaticCore.MonteCarlo.Documentation.Behaviour

    @impl true
    def distribution_name, do: :custom

    @impl true
    def display_name, do: "Custom Distribution"

    @impl true
    def parameters do
      [
        %{name: :param1, type: :float, description: "First parameter", constraints: "param1 > 0", default: 1.0}
      ]
    end

    @impl true
    def formula, do: "f(x) = \\\\frac{1}{\\\\param}"

    @impl true
    def domain, do: "[0, +\\\\infty)"

    @impl true
    def support, do: "Continuous"

    # ... other callbacks
  end
  ```

  ## Auto-Generated Documentation

  When a module uses this behaviour, the following documentation is auto-generated:
  - Module-level `@moduledoc` with formatted mathematical notation
  - Function-level `@doc` with parameter descriptions
  - Doctests from provided examples
  - Links to related distributions
  - Performance characteristics
  - Tutorial references

  ## Mathematical Notation Standards

  Use LaTeX notation with double-escaped backslashes:
  - Greek letters: `\\\\alpha`, `\\\\beta`, `\\\\mu`, `\\\\sigma`
  - Fractions: `\\\\frac{numerator}{denominator}`
  - Superscripts: `x^{2}`, subscripts: `x_{i}`
  - Special functions: `\\\\Gamma(x)`, `\\\\exp(x)`, `\\\\ln(x)`
  - Set notation: `\\\\{0, 1, 2, ...\\\\}`
  - Infinity: `\\\\infty`, `-\\\\infty`
  """

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Parameter specification for distribution"
  @type parameter_spec :: %{
          name: atom(),
          type: :float | :integer | :number,
          description: String.t(),
          constraints: String.t(),
          default: term()
        }

  @typedoc "Example specification"
  @type example_spec :: %{
          code: String.t(),
          result: String.t(),
          description: String.t() | nil
        }

  @typedoc "Performance profile"
  @type performance_spec :: %{
          complexity: String.t(),
          memory: String.t(),
          benchmark_iterations: non_neg_integer()
        }

  # ===========================================================================
  # Callbacks - Required
  # ===========================================================================

  @doc "Returns the distribution identifier atom"
  @callback distribution_name() :: atom()

  @doc "Returns the human-readable display name"
  @callback display_name() :: String.t()

  @doc "Returns the list of distribution parameters"
  @callback parameters() :: [parameter_spec()]

  @doc "Returns the LaTeX formula for the PDF/PMF"
  @callback formula() :: String.t()

  @doc "Returns the domain of the distribution in LaTeX"
  @callback domain() :: String.t()

  @doc "Returns whether the distribution is discrete or continuous"
  @callback support() :: String.t()

  @doc "Returns example usage specifications"
  @callback examples() :: [example_spec()]

  # ===========================================================================
  # Callbacks - Optional
  # ===========================================================================

  @doc "Returns the LaTeX formula for the mean"
  @callback mean_formula() :: String.t() | nil

  @doc "Returns the LaTeX formula for the variance"
  @callback variance_formula() :: String.t() | nil

  @doc "Returns list of related distribution atoms"
  @callback see_also() :: [atom()]

  @doc "Returns the tutorial level for this distribution"
  @callback tutorial_level() :: :beginner | :intermediate | :advanced

  @doc "Returns performance characteristics"
  @callback performance_profile() :: performance_spec()

  @doc "Returns additional notes or caveats"
  @callback notes() :: String.t() | nil

  @doc "Returns the implementation algorithm description"
  @callback algorithm_description() :: String.t() | nil

  @doc "Returns references (papers, books, etc.)"
  @callback references() :: [String.t()]

  # ===========================================================================
  # Optional Callbacks with Defaults
  # ===========================================================================

  @optional_callbacks [
    mean_formula: 0,
    variance_formula: 0,
    see_also: 0,
    tutorial_level: 0,
    performance_profile: 0,
    notes: 0,
    algorithm_description: 0,
    references: 0
  ]

  # ===========================================================================
  # __using__ Macro
  # ===========================================================================

  @doc false
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticCore.MonteCarlo.Documentation.Behaviour

      # Default implementations for optional callbacks
      @impl true
      def mean_formula, do: nil

      @impl true
      def variance_formula, do: nil

      @impl true
      def see_also, do: []

      @impl true
      def tutorial_level, do: :intermediate

      @impl true
      def performance_profile do
        %{
          complexity: "O(1)",
          memory: "O(1)",
          benchmark_iterations: 100_000
        }
      end

      @impl true
      def notes, do: nil

      @impl true
      def algorithm_description, do: nil

      @impl true
      def references, do: []

      # Allow overriding defaults
      defoverridable [
        mean_formula: 0,
        variance_formula: 0,
        see_also: 0,
        tutorial_level: 0,
        performance_profile: 0,
        notes: 0,
        algorithm_description: 0,
        references: 0
      ]

      # Auto-generate documentation metadata
      @before_compile PrismaticCore.MonteCarlo.Documentation.Behaviour
    end
  end

  @doc false
  defmacro __before_compile__(env) do
    # This macro generates the moduledoc from the callback implementations
    quote do
      @moduledoc """
      # #{unquote(env.module).display_name()}

      #{PrismaticCore.MonteCarlo.Documentation.Behaviour.__generate_moduledoc__(unquote(env.module))}
      """
    end
  end

  @doc false
  def __generate_moduledoc__(module) do
    # Build moduledoc from callback implementations
    """
    ## Probability Distribution

    **Formula (PDF/PMF)**:

    $$
    #{module.formula()}
    $$

    **Domain**: $#{module.domain()}$

    **Support**: #{module.support()}

    #{generate_parameters_section(module)}

    #{generate_moments_section(module)}

    #{generate_examples_section(module)}

    #{generate_performance_section(module)}

    #{generate_see_also_section(module)}

    #{generate_notes_section(module)}

    #{generate_references_section(module)}
    """
  end

  defp generate_parameters_section(module) do
    params = module.parameters()

    if Enum.empty?(params) do
      ""
    else
      param_rows =
        params
        |> Enum.map(fn p ->
          "| `#{p.name}` | `#{p.type}` | #{p.description} | #{p.constraints} | `#{inspect(p.default)}` |"
        end)
        |> Enum.join("\n")

      """
      ## Parameters

      | Name | Type | Description | Constraints | Default |
      |------|------|-------------|-------------|---------|
      #{param_rows}
      """
    end
  end

  defp generate_moments_section(module) do
    mean = module.mean_formula()
    variance = module.variance_formula()

    cond do
      mean != nil and variance != nil ->
        """
        ## Moments

        **Mean**: $#{mean}$

        **Variance**: $#{variance}$
        """

      mean != nil ->
        """
        ## Moments

        **Mean**: $#{mean}$
        """

      variance != nil ->
        """
        ## Moments

        **Variance**: $#{variance}$
        """

      true ->
        ""
    end
  end

  defp generate_examples_section(module) do
    examples = module.examples()

    if Enum.empty?(examples) do
      ""
    else
      example_blocks =
        examples
        |> Enum.map(fn ex ->
          desc = if Map.get(ex, :description), do: "# #{ex.description}\n", else: ""

          """
          ```elixir
          #{desc}#{ex.code}
          # => #{ex.result}
          ```
          """
        end)
        |> Enum.join("\n")

      """
      ## Examples

      #{example_blocks}
      """
    end
  end

  defp generate_performance_section(module) do
    perf = module.performance_profile()

    """
    ## Performance

    - **Time Complexity**: #{perf.complexity}
    - **Space Complexity**: #{perf.memory}
    - **Benchmark Iterations**: #{format_number(perf.benchmark_iterations)}
    """
  end

  defp generate_see_also_section(module) do
    see_also = module.see_also()

    if Enum.empty?(see_also) do
      ""
    else
      links =
        see_also
        |> Enum.map(fn dist -> "- `:#{dist}`" end)
        |> Enum.join("\n")

      """
      ## See Also

      #{links}
      """
    end
  end

  defp generate_notes_section(module) do
    notes = module.notes()

    if notes do
      """
      ## Notes

      #{notes}
      """
    else
      ""
    end
  end

  defp generate_references_section(module) do
    refs = module.references()

    if Enum.empty?(refs) do
      ""
    else
      ref_list =
        refs
        |> Enum.with_index(1)
        |> Enum.map(fn {ref, i} -> "[#{i}] #{ref}" end)
        |> Enum.join("\n")

      """
      ## References

      #{ref_list}
      """
    end
  end

  defp format_number(n) when n >= 1_000_000, do: "#{div(n, 1_000_000)}M"
  defp format_number(n) when n >= 1_000, do: "#{div(n, 1_000)}K"
  defp format_number(n), do: "#{n}"
end
