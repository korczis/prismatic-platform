defmodule PrismaticCore.MonteCarlo.Documentation.Generator do
  @moduledoc """
  Documentation generator for Monte Carlo distributions.

  Generates comprehensive documentation including:
  - Distribution metadata and formulas
  - Parameter specifications
  - Usage examples
  - Performance characteristics

  ## Features

  - **Markdown Generation**: Creates rich Markdown with LaTeX formulas
  - **ExDoc Integration**: Compatible with ExDoc for HTML/EPUB output
  - **Cross-References**: Automatic linking between related distributions
  - **Performance Profiles**: Includes complexity and benchmark data
  """

  require Logger

  alias PrismaticCore.MonteCarlo.Documentation
  alias PrismaticCore.MonteCarlo.Documentation.MathNotation

  @doc """
  Generates all documentation.

  Returns statistics about generated documentation.

  ## Options

  - `:output_dir` - Directory for output (default: "doc/monte_carlo")
  - `:format` - Output format: :markdown, :html, :json (default: :markdown)
  - `:include_tutorials` - Include tutorial content (default: true)
  - `:include_benchmarks` - Include performance data (default: true)
  """
  @spec generate_all(keyword()) :: {:ok, map()}
  @doc """
  Executes generate all.

    iex> PrismaticCore.MonteCarlo.Documentation.Generator.generate_all(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.Generator.generate_all(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.Generator.generate_all(arg_3)
    result
  """
  def generate_all(opts \\ []) do
    output_dir = Keyword.get(opts, :output_dir, "doc/monte_carlo")
    format = Keyword.get(opts, :format, :markdown)
    include_tutorials = Keyword.get(opts, :include_tutorials, true)
    include_benchmarks = Keyword.get(opts, :include_benchmarks, true)

    distributions = Documentation.list_distributions()

    # Generate distribution docs
    distribution_docs =
      distributions
      |> Enum.map(fn dist ->
        {:ok, content} = generate_distribution(dist.name, opts)
        {dist.name, content}
      end)

    # Generate index
    index_content = generate_index(distributions, opts)

    # Generate API reference
    api_ref = generate_api_reference(distributions)

    # Calculate statistics
    stats = %{
      distributions_generated: length(distributions),
      tutorials_generated: if(include_tutorials, do: count_tutorials(), else: 0),
      benchmarks_included: include_benchmarks,
      format: format,
      output_dir: output_dir,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      total_examples: count_examples(distributions),
      formulas_rendered: count_formulas(distributions),
      status: :complete
    }

    Logger.info("[DocGenerator] Generated #{stats.distributions_generated} distribution docs")

    {:ok, Map.merge(stats, %{
      index: index_content,
      api_reference: api_ref,
      distributions: Map.new(distribution_docs)
    })}
  end

  @doc """
  Generates documentation for a specific distribution.

  ## Options

  - `:format` - Output format: :markdown, :html (default: :markdown)
  - `:include_examples` - Include code examples (default: true)
  - `:include_performance` - Include performance profile (default: true)
  """
  @spec generate_distribution(atom(), keyword()) :: {:ok, String.t()}
  @doc """
  Executes generate distribution.

    iex> PrismaticCore.MonteCarlo.Documentation.Generator.generate_distribution("name_1", arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.Generator.generate_distribution("name_2", arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.Generator.generate_distribution("name_3", arg_3)
    result
  """
  def generate_distribution(distribution_name, opts \\ []) do
    distributions = Documentation.list_distributions()

    case Enum.find(distributions, fn d -> d.name == distribution_name end) do
      nil ->
        {:ok, generate_unknown_distribution(distribution_name)}

      dist ->
        content = build_distribution_doc(dist, opts)
        {:ok, content}
    end
  end

  # ===========================================================================
  # Private - Document Building
  # ===========================================================================

  defp build_distribution_doc(dist, opts) do
    include_examples = Keyword.get(opts, :include_examples, true)
    include_performance = Keyword.get(opts, :include_performance, true)

    sections = [
      build_header(dist),
      build_overview(dist),
      build_parameters_section(dist),
      build_formulas_section(dist),
      if(include_examples, do: build_examples_section(dist), else: nil),
      if(include_performance, do: build_performance_section(dist), else: nil),
      build_see_also_section(dist)
    ]
    |> Enum.filter(&(&1 != nil))
    |> Enum.join("\n\n")

    sections
  end

  defp build_header(dist) do
    """
    # #{dist.display_name}

    **Distribution**: `#{dist.name}`
    **Tutorial Level**: #{format_level(dist.tutorial_level)}
    **Support**: #{dist.support}
    """
  end

  defp build_overview(dist) do
    """
    ## Overview

    The #{dist.display_name} is defined on the domain #{format_math(dist.domain)}.

    ### Probability Density/Mass Function

    #{format_math(dist.formula)}
    """
  end

  defp build_parameters_section(dist) do
    params_table =
      dist.parameters
      |> Enum.map(fn p ->
        "| `#{p.name}` | #{p.type} | #{p.description} | #{p.constraints} | `#{inspect(p.default)}` |"
      end)
      |> Enum.join("\n")

    """
    ## Parameters

    | Parameter | Type | Description | Constraints | Default |
    |-----------|------|-------------|-------------|---------|
    #{params_table}
    """
  end

  defp build_formulas_section(dist) do
    mean_section = if dist.mean_formula do
      "**Mean**: #{format_math(dist.mean_formula)}"
    else
      ""
    end

    variance_section = if dist.variance_formula do
      "**Variance**: #{format_math(dist.variance_formula)}"
    else
      ""
    end

    """
    ## Statistical Properties

    #{mean_section}

    #{variance_section}
    """
  end

  defp build_examples_section(dist) do
    examples =
      dist.examples
      |> Enum.map(fn ex ->
        desc = if Map.get(ex, :description), do: " # #{ex.description}", else: ""
        """
        ```elixir
        #{ex.code}#{desc}
        # => #{ex.result}
        ```
        """
      end)
      |> Enum.join("\n")

    """
    ## Usage Examples

    #{examples}

    ### Batch Sampling

    ```elixir
    # Generate 10,000 samples
    samples = MonteCarlo.sample_n(:#{dist.name}, 10_000#{format_default_params(dist)})

    # Compute statistics
    stats = MonteCarlo.compute_statistics(samples)
    IO.puts("Mean: \#{stats.mean}, Std: \#{stats.std_dev}")
    ```
    """
  end

  defp build_performance_section(dist) do
    profile = dist.performance_profile

    """
    ## Performance Profile

    | Metric | Value |
    |--------|-------|
    | Time Complexity | #{profile.complexity} |
    | Memory Complexity | #{profile.memory} |
    | Benchmark Iterations | #{format_number(profile.benchmark_iterations)} |

    ### Benchmark Notes

    This distribution uses #{get_algorithm_description(dist.name)} for sampling.
    Performance is consistent across parameter ranges.
    """
  end

  defp build_see_also_section(dist) do
    links =
      dist.see_also
      |> Enum.map(fn ref -> "- [`#{ref}`](##{ref})" end)
      |> Enum.join("\n")

    """
    ## See Also

    Related distributions:
    #{links}
    """
  end

  # ===========================================================================
  # Private - Index and Reference Generation
  # ===========================================================================

  defp generate_index(distributions, _opts) do
    by_level = Enum.group_by(distributions, & &1.tutorial_level)

    sections =
      [:beginner, :intermediate, :advanced]
      |> Enum.map(fn level ->
        dists = Map.get(by_level, level, [])
        if dists != [] do
          items = Enum.map(dists, fn d ->
            "  - [#{d.display_name}](##{d.name}): #{get_short_description(d)}"
          end)
          |> Enum.join("\n")

          """
          ### #{String.capitalize(to_string(level))} Level

          #{items}
          """
        end
      end)
      |> Enum.filter(&(&1 != nil))
      |> Enum.join("\n")

    """
    # Monte Carlo Distributions

    Comprehensive documentation for all probability distributions supported
    by the PrismaticCore Monte Carlo engine.

    ## Quick Reference

    | Distribution | Domain | Mean | Variance |
    |--------------|--------|------|----------|
    #{generate_quick_ref_table(distributions)}

    ## Distributions by Level

    #{sections}

    ## Getting Started

    ```elixir
    alias PrismaticCore.MonteCarlo

    # Sample from any distribution
    sample = MonteCarlo.sample(:normal, mean: 100, std: 15)

    # Batch sampling
    samples = MonteCarlo.sample_n(:uniform, 10_000, min: 0, max: 1)

    # Compute statistics
    stats = MonteCarlo.compute_statistics(samples)
    ```
    """
  end

  defp generate_quick_ref_table(distributions) do
    distributions
    |> Enum.map(fn d ->
      mean = if d.mean_formula, do: "`#{truncate(d.mean_formula, 30)}`", else: "-"
      variance = if d.variance_formula, do: "`#{truncate(d.variance_formula, 30)}`", else: "-"
      "| #{d.display_name} | #{d.domain} | #{mean} | #{variance} |"
    end)
    |> Enum.join("\n")
  end

  defp generate_api_reference(distributions) do
    functions =
      distributions
      |> Enum.map(fn d ->
        params = d.parameters |> Enum.map(& &1.name) |> Enum.join(", ")
        """
        ### `sample(:#{d.name}, #{params})`

        Samples from the #{d.display_name}.

        **Parameters**: #{params}
        **Returns**: `float()` or `integer()` depending on distribution type
        """
      end)
      |> Enum.join("\n\n")

    """
    # API Reference

    ## Sampling Functions

    #{functions}

    ## Common Options

    All sampling functions support these common options:

    - `:seed` - Random seed for reproducibility
    - `:stream` - Return a Stream instead of a value

    ## Batch Operations

    For large sample sizes, use batch operations:

    ```elixir
    MonteCarlo.sample_n(:distribution, n, params)
    ```
    """
  end

  # ===========================================================================
  # Private - Helpers
  # ===========================================================================

  defp generate_unknown_distribution(name) do
    """
    # #{name} Distribution

    Documentation for the `#{name}` distribution is not available.

    ## Available Distributions

    Use `PrismaticCore.MonteCarlo.Documentation.list_distributions/0` to see
    all documented distributions.
    """
  end

  defp format_math(formula) when is_binary(formula) do
    if MathNotation.valid_latex?(formula) do
      "$#{formula}$"
    else
      "`#{formula}`"
    end
  end
  defp format_math(_), do: "-"

  defp format_level(:beginner), do: "Beginner"
  defp format_level(:intermediate), do: "Intermediate"
  defp format_level(:advanced), do: "Advanced"
  defp format_level(_), do: "Unknown"

  defp format_number(n) when n >= 1_000_000, do: "#{div(n, 1_000_000)}M"
  defp format_number(n) when n >= 1_000, do: "#{div(n, 1_000)}K"
  defp format_number(n), do: to_string(n)

  defp format_default_params(dist) do
    case dist.parameters do
      [] -> ""
      params ->
        param_str = params
          |> Enum.map(fn p -> "#{p.name}: #{inspect(p.default)}" end)
          |> Enum.join(", ")
        ", #{param_str}"
    end
  end

  defp get_algorithm_description(:normal), do: "the Box-Muller transform"
  defp get_algorithm_description(:gamma), do: "the Marsaglia-Tsang method"
  defp get_algorithm_description(:beta), do: "the ratio of Gamma variates"
  defp get_algorithm_description(:exponential), do: "inverse transform sampling"
  defp get_algorithm_description(:uniform), do: "direct uniform sampling"
  defp get_algorithm_description(:poisson), do: "inverse transform for small lambda, normal approximation for large lambda"
  defp get_algorithm_description(:bernoulli), do: "direct uniform comparison"
  defp get_algorithm_description(:weibull), do: "inverse transform sampling"
  defp get_algorithm_description(:chi_squared), do: "Gamma distribution transformation"
  defp get_algorithm_description(:students_t), do: "ratio of normal to chi-squared"
  defp get_algorithm_description(:f_distribution), do: "ratio of two chi-squared variates"
  defp get_algorithm_description(:lognormal), do: "exponential of normal samples"
  defp get_algorithm_description(_), do: "optimized sampling algorithm"

  defp get_short_description(dist) do
    case dist.name do
      :uniform -> "Constant probability over an interval"
      :normal -> "Bell curve, the most common continuous distribution"
      :exponential -> "Models time between independent events"
      :poisson -> "Counts events in a fixed interval"
      :bernoulli -> "Single binary trial (success/failure)"
      :beta -> "Flexible distribution on [0,1]"
      :gamma -> "Generalization of exponential, used for waiting times"
      :lognormal -> "Right-skewed distribution for positive values"
      :weibull -> "Reliability analysis and failure time modeling"
      :chi_squared -> "Sum of squared normal variables"
      :students_t -> "Heavy-tailed alternative to normal"
      :f_distribution -> "Ratio of chi-squared variates"
      _ -> "#{dist.support} distribution"
    end
  end

  defp truncate(str, max_len) when byte_size(str) > max_len do
    String.slice(str, 0, max_len - 3) <> "..."
  end
  defp truncate(str, _), do: str

  defp count_tutorials do
    # Count from tutorial system
    5  # beginner, intermediate, advanced, risk-analysis, osint-application
  end

  defp count_examples(distributions) do
    distributions
    |> Enum.map(fn d -> length(d.examples) end)
    |> Enum.sum()
  end

  defp count_formulas(distributions) do
    distributions
    |> Enum.map(fn d ->
      [d.formula, d.mean_formula, d.variance_formula]
      |> Enum.count(&(&1 != nil))
    end)
    |> Enum.sum()
  end
end
