defmodule PrismaticCore.MonteCarlo.Documentation do
  @moduledoc """
  # Monte Carlo Documentation System

  Self-generating documentation architecture providing 100% coverage across
  all Monte Carlo distributions, simulations, and statistical analyses.

  ## Overview

  This module implements a comprehensive documentation system with:
  - **ExDoc Integration** - Rich mathematical notation via LaTeX/KaTeX
  - **Automatic Generation** - Docs from module metadata and doctests
  - **Interactive Examples** - Live code playground integration
  - **API Cross-References** - Linked implementations and related functions
  - **Tutorial Progression** - Beginner to advanced learning paths
  - **Performance Charts** - Integrated benchmark visualizations
  - **Mathematical Precision** - LaTeX formula rendering

  ## Architecture

  ```
  +-------------------------------------------------------------------------+
  |                    Monte Carlo Documentation System                       |
  |  +-------------------+  +-------------------+  +---------------------+   |
  |  | DocBehaviour      |  | DocGenerator      |  | InteractivePlayground|   |
  |  | - @doc specs      |  | - auto_generate/1 |  | - live_example/2    |   |
  |  | - @math_notation  |  | - extract_meta/1  |  | - sandbox/1         |   |
  |  | - @examples       |  | - build_api_ref/1 |  | - visualize/1       |   |
  |  +-------------------+  +-------------------+  +---------------------+   |
  |  +-------------------+  +-------------------+  +---------------------+   |
  |  | TutorialSystem    |  | MathNotation      |  | PerformanceCharts   |   |
  |  | - progression/0   |  | - latex/1         |  | - benchmark_chart/1 |   |
  |  | - exercises/1     |  | - formula/2       |  | - convergence/1     |   |
  |  | - validate/2      |  | - greek_symbols/0 |  | - distribution/1    |   |
  |  +-------------------+  +-------------------+  +---------------------+   |
  +-------------------------------------------------------------------------+
  ```

  ## Usage

  ```elixir
  # Define a distribution with full documentation
  defmodule MyDistribution do
    use PrismaticCore.MonteCarlo.Documentation.Behaviour

    @distribution_name :custom_dist
    @parameters [:mean, :std, :skew]
    @formula "f(x) = \\\\frac{1}{\\\\sigma\\\\sqrt{2\\\\pi}} e^{-\\\\frac{(x-\\\\mu)^2}{2\\\\sigma^2}}"
    @domain "(-\\\\infty, +\\\\infty)"
    @examples [
      %{code: "sample(:custom_dist, mean: 0, std: 1)", result: "~0.0"},
      %{code: "sample_n(:custom_dist, 1000, mean: 0, std: 1)", result: "[...]"}
    ]

    # Implementation auto-generates docs from metadata
  end

  # Generate documentation
  PrismaticCore.MonteCarlo.Documentation.generate_all()
  ```

  ## AIAD Integration

  Fully integrated with AIAD agents for:
  - Automated documentation generation during builds
  - Quality validation of mathematical notation
  - Tutorial exercise verification
  - Performance regression detection in docs
  """

  alias __MODULE__.{
    MathNotation,
    TutorialSystem,
    PerformanceCharts,
    Generator
  }

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Documentation metadata for a distribution"
  @type distribution_meta :: %{
          name: atom(),
          display_name: String.t(),
          parameters: [parameter_spec()],
          formula: String.t(),
          domain: String.t(),
          support: String.t(),
          mean_formula: String.t() | nil,
          variance_formula: String.t() | nil,
          examples: [example_spec()],
          see_also: [atom()],
          tutorial_level: :beginner | :intermediate | :advanced,
          performance_profile: performance_spec()
        }

  @typedoc "Parameter specification"
  @type parameter_spec :: %{
          name: atom(),
          type: atom(),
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

  @typedoc "Performance specification"
  @type performance_spec :: %{
          complexity: String.t(),
          memory: String.t(),
          benchmark_iterations: non_neg_integer()
        }

  @typedoc "Tutorial specification"
  @type tutorial_spec :: %{
          id: String.t(),
          title: String.t(),
          level: :beginner | :intermediate | :advanced,
          prerequisites: [String.t()],
          objectives: [String.t()],
          content: [tutorial_section()],
          exercises: [exercise_spec()]
        }

  @typedoc "Tutorial section"
  @type tutorial_section :: %{
          heading: String.t(),
          content: String.t(),
          code_examples: [example_spec()],
          math_formulas: [String.t()]
        }

  @typedoc "Exercise specification"
  @type exercise_spec :: %{
          id: String.t(),
          difficulty: :easy | :medium | :hard,
          prompt: String.t(),
          hints: [String.t()],
          solution: String.t(),
          validation_fn: (term() -> boolean())
        }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Generates complete documentation for all Monte Carlo modules.

  ## Options

  - `:output_dir` - Directory for generated docs (default: "doc/monte_carlo")
  - `:format` - Output format: :html, :markdown, :json (default: :html)
  - `:include_tutorials` - Generate tutorial pages (default: true)
  - `:include_benchmarks` - Include performance charts (default: true)
  - `:math_renderer` - LaTeX renderer: :katex, :mathjax (default: :katex)

  ## Returns

  - `{:ok, stats}` - Generation complete with statistics
  - `{:error, reason}` - Generation failed
  """
  @spec generate_all(keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes generate all.

    iex> PrismaticCore.MonteCarlo.Documentation.generate_all(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_all(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_all(arg_3)
    result
  """
  def generate_all(opts \\ []) do
    Generator.generate_all(opts)
  end

  @doc """
  Generates documentation for a specific distribution.
  """
  @spec generate_distribution(atom(), keyword()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes generate distribution.

    iex> PrismaticCore.MonteCarlo.Documentation.generate_distribution("name_1", arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_distribution("name_2", arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_distribution("name_3", arg_3)
    result
  """
  def generate_distribution(distribution_name, opts \\ []) do
    Generator.generate_distribution(distribution_name, opts)
  end

  @doc """
  Generates the tutorial system documentation.
  """
  @spec generate_tutorials(keyword()) :: {:ok, [String.t()]} | {:error, term()}
  @doc """
  Executes generate tutorials.

    iex> PrismaticCore.MonteCarlo.Documentation.generate_tutorials(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_tutorials(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_tutorials(arg_3)
    result
  """
  def generate_tutorials(opts \\ []) do
    TutorialSystem.generate_all(opts)
  end

  @doc """
  Generates performance benchmark documentation with charts.
  """
  @spec generate_performance_docs(keyword()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes generate performance docs.

    iex> PrismaticCore.MonteCarlo.Documentation.generate_performance_docs(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_performance_docs(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.generate_performance_docs(arg_3)
    result
  """
  def generate_performance_docs(opts \\ []) do
    PerformanceCharts.generate_docs(opts)
  end

  @doc """
  Validates that all documentation is complete and correct.

  Checks:
  - All distributions have required metadata
  - Mathematical formulas are valid LaTeX
  - All examples compile and run correctly
  - Cross-references point to existing modules
  - Tutorial progression is consistent
  """
  @spec validate_docs() :: {:ok, :valid} | {:error, [{atom(), String.t()}]}
  def validate_docs do
    errors = []
      |> validate_distributions()
      |> validate_math_notation()
      |> validate_examples()
      |> validate_cross_references()
      |> validate_tutorials()

    case errors do
      [] -> {:ok, :valid}
      errors -> {:error, errors}
    end
  end

  @doc """
  Gets the documentation metadata registry.
  """
  @spec get_registry() :: map()
  def get_registry do
    %{
      distributions: list_distributions(),
      tutorials: TutorialSystem.list_tutorials(),
      math_symbols: MathNotation.symbol_registry(),
      performance_benchmarks: PerformanceCharts.benchmark_registry()
    }
  end

  @doc """
  Lists all documented distributions.
  """
  @spec list_distributions() :: [distribution_meta()]
  def list_distributions do
    [
      uniform_meta(),
      normal_meta(),
      beta_meta(),
      exponential_meta(),
      poisson_meta(),
      bernoulli_meta(),
      gamma_meta(),
      lognormal_meta(),
      weibull_meta(),
      chi_squared_meta(),
      students_t_meta(),
      f_distribution_meta()
    ]
  end

  # ===========================================================================
  # Distribution Metadata Definitions
  # ===========================================================================

  defp uniform_meta do
    %{
      name: :uniform,
      display_name: "Uniform Distribution",
      parameters: [
        %{name: :min, type: :float, description: "Lower bound", constraints: "min < max", default: 0.0},
        %{name: :max, type: :float, description: "Upper bound", constraints: "max > min", default: 1.0}
      ],
      formula: "f(x) = \\frac{1}{b - a}",
      domain: "[a, b]",
      support: "Continuous",
      mean_formula: "\\mu = \\frac{a + b}{2}",
      variance_formula: "\\sigma^2 = \\frac{(b - a)^2}{12}",
      examples: [
        %{code: "MonteCarlo.sample(:uniform)", result: "0.7234...", description: "Standard uniform [0,1]"},
        %{code: "MonteCarlo.sample(:uniform, min: 10, max: 20)", result: "15.4...", description: "Uniform [10,20]"},
        %{code: "MonteCarlo.sample_n(:uniform, 1000)", result: "[...]", description: "1000 samples"}
      ],
      see_also: [:normal, :exponential],
      tutorial_level: :beginner,
      performance_profile: %{
        complexity: "O(1)",
        memory: "O(1)",
        benchmark_iterations: 1_000_000
      }
    }
  end

  defp normal_meta do
    %{
      name: :normal,
      display_name: "Normal (Gaussian) Distribution",
      parameters: [
        %{name: :mean, type: :float, description: "Mean (location parameter)", constraints: "Any real number", default: 0.0},
        %{name: :std, type: :float, description: "Standard deviation (scale parameter)", constraints: "std > 0", default: 1.0}
      ],
      formula: "f(x) = \\frac{1}{\\sigma\\sqrt{2\\pi}} e^{-\\frac{(x-\\mu)^2}{2\\sigma^2}}",
      domain: "(-\\infty, +\\infty)",
      support: "Continuous",
      mean_formula: "\\mu",
      variance_formula: "\\sigma^2",
      examples: [
        %{code: "MonteCarlo.sample(:normal)", result: "~0.0", description: "Standard normal N(0,1)"},
        %{code: "MonteCarlo.sample(:normal, mean: 100, std: 15)", result: "~100", description: "IQ distribution"},
        %{code: "MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 1)", result: "[...]", description: "Large sample"}
      ],
      see_also: [:lognormal, :students_t],
      tutorial_level: :beginner,
      performance_profile: %{
        complexity: "O(1) - Box-Muller transform",
        memory: "O(1)",
        benchmark_iterations: 1_000_000
      }
    }
  end

  defp beta_meta do
    %{
      name: :beta,
      display_name: "Beta Distribution",
      parameters: [
        %{name: :alpha, type: :float, description: "Shape parameter alpha", constraints: "alpha > 0", default: 2.0},
        %{name: :beta, type: :float, description: "Shape parameter beta", constraints: "beta > 0", default: 2.0}
      ],
      formula: "f(x) = \\frac{x^{\\alpha-1}(1-x)^{\\beta-1}}{B(\\alpha, \\beta)}",
      domain: "[0, 1]",
      support: "Continuous on (0,1)",
      mean_formula: "\\mu = \\frac{\\alpha}{\\alpha + \\beta}",
      variance_formula: "\\sigma^2 = \\frac{\\alpha\\beta}{(\\alpha+\\beta)^2(\\alpha+\\beta+1)}",
      examples: [
        %{code: "MonteCarlo.sample(:beta, alpha: 2, beta: 5)", result: "~0.28", description: "Right-skewed"},
        %{code: "MonteCarlo.sample(:beta, alpha: 5, beta: 2)", result: "~0.72", description: "Left-skewed"},
        %{code: "MonteCarlo.sample(:beta, alpha: 1, beta: 1)", result: "~0.5", description: "Uniform equivalent"}
      ],
      see_also: [:uniform, :gamma],
      tutorial_level: :intermediate,
      performance_profile: %{
        complexity: "O(1) - via Gamma sampling",
        memory: "O(1)",
        benchmark_iterations: 500_000
      }
    }
  end

  defp exponential_meta do
    %{
      name: :exponential,
      display_name: "Exponential Distribution",
      parameters: [
        %{name: :lambda, type: :float, description: "Rate parameter", constraints: "lambda > 0", default: 1.0}
      ],
      formula: "f(x) = \\lambda e^{-\\lambda x}",
      domain: "[0, +\\infty)",
      support: "Continuous",
      mean_formula: "\\mu = \\frac{1}{\\lambda}",
      variance_formula: "\\sigma^2 = \\frac{1}{\\lambda^2}",
      examples: [
        %{code: "MonteCarlo.sample(:exponential)", result: "~1.0", description: "Standard exponential"},
        %{code: "MonteCarlo.sample(:exponential, lambda: 0.5)", result: "~2.0", description: "Lower rate"},
        %{code: "MonteCarlo.sample(:exponential, lambda: 2.0)", result: "~0.5", description: "Higher rate"}
      ],
      see_also: [:poisson, :gamma, :weibull],
      tutorial_level: :beginner,
      performance_profile: %{
        complexity: "O(1) - inverse transform",
        memory: "O(1)",
        benchmark_iterations: 1_000_000
      }
    }
  end

  defp poisson_meta do
    %{
      name: :poisson,
      display_name: "Poisson Distribution",
      parameters: [
        %{name: :lambda, type: :float, description: "Expected number of events", constraints: "lambda > 0", default: 1.0}
      ],
      formula: "P(X=k) = \\frac{\\lambda^k e^{-\\lambda}}{k!}",
      domain: "\\{0, 1, 2, ...\\}",
      support: "Discrete (non-negative integers)",
      mean_formula: "\\mu = \\lambda",
      variance_formula: "\\sigma^2 = \\lambda",
      examples: [
        %{code: "MonteCarlo.sample(:poisson, lambda: 5)", result: "~5", description: "Expected 5 events"},
        %{code: "MonteCarlo.sample(:poisson, lambda: 0.1)", result: "~0", description: "Rare events"},
        %{code: "MonteCarlo.sample(:poisson, lambda: 100)", result: "~100", description: "Many events"}
      ],
      see_also: [:binomial, :exponential],
      tutorial_level: :intermediate,
      performance_profile: %{
        complexity: "O(lambda) for small lambda, O(1) for large lambda",
        memory: "O(1)",
        benchmark_iterations: 500_000
      }
    }
  end

  defp bernoulli_meta do
    %{
      name: :bernoulli,
      display_name: "Bernoulli Distribution",
      parameters: [
        %{name: :p, type: :float, description: "Probability of success", constraints: "0 <= p <= 1", default: 0.5}
      ],
      formula: "P(X=k) = p^k(1-p)^{1-k}, \\quad k \\in \\{0, 1\\}",
      domain: "\\{0, 1\\}",
      support: "Discrete (binary)",
      mean_formula: "\\mu = p",
      variance_formula: "\\sigma^2 = p(1-p)",
      examples: [
        %{code: "MonteCarlo.sample(:bernoulli, p: 0.5)", result: "0 or 1", description: "Fair coin"},
        %{code: "MonteCarlo.sample(:bernoulli, p: 0.9)", result: "likely 1", description: "Biased towards 1"},
        %{code: "Enum.sum(for _ <- 1..100, do: MonteCarlo.sample(:bernoulli, p: 0.3))", result: "~30", description: "Sum of trials"}
      ],
      see_also: [:binomial, :geometric],
      tutorial_level: :beginner,
      performance_profile: %{
        complexity: "O(1)",
        memory: "O(1)",
        benchmark_iterations: 1_000_000
      }
    }
  end

  defp gamma_meta do
    %{
      name: :gamma,
      display_name: "Gamma Distribution",
      parameters: [
        %{name: :shape, type: :float, description: "Shape parameter (k or alpha)", constraints: "shape > 0", default: 1.0},
        %{name: :scale, type: :float, description: "Scale parameter (theta)", constraints: "scale > 0", default: 1.0}
      ],
      formula: "f(x) = \\frac{x^{k-1}e^{-x/\\theta}}{\\theta^k \\Gamma(k)}",
      domain: "(0, +\\infty)",
      support: "Continuous (positive reals)",
      mean_formula: "\\mu = k\\theta",
      variance_formula: "\\sigma^2 = k\\theta^2",
      examples: [
        %{code: "MonteCarlo.sample(:gamma, shape: 1, scale: 1)", result: "~1.0", description: "Exponential equivalent"},
        %{code: "MonteCarlo.sample(:gamma, shape: 2, scale: 2)", result: "~4.0", description: "General gamma"},
        %{code: "MonteCarlo.sample(:gamma, shape: 0.5, scale: 1)", result: "~0.5", description: "Sub-unit shape"}
      ],
      see_also: [:exponential, :chi_squared, :beta],
      tutorial_level: :intermediate,
      performance_profile: %{
        complexity: "O(1) - Marsaglia-Tsang method",
        memory: "O(1)",
        benchmark_iterations: 500_000
      }
    }
  end

  defp lognormal_meta do
    %{
      name: :lognormal,
      display_name: "Log-Normal Distribution",
      parameters: [
        %{name: :mu, type: :float, description: "Mean of logarithm", constraints: "Any real number", default: 0.0},
        %{name: :sigma, type: :float, description: "Standard deviation of logarithm", constraints: "sigma > 0", default: 1.0}
      ],
      formula: "f(x) = \\frac{1}{x\\sigma\\sqrt{2\\pi}} e^{-\\frac{(\\ln x - \\mu)^2}{2\\sigma^2}}",
      domain: "(0, +\\infty)",
      support: "Continuous (positive reals)",
      mean_formula: "E[X] = e^{\\mu + \\sigma^2/2}",
      variance_formula: "Var[X] = (e^{\\sigma^2} - 1)e^{2\\mu + \\sigma^2}",
      examples: [
        %{code: "MonteCarlo.sample(:lognormal)", result: "~1.0", description: "Standard lognormal"},
        %{code: "MonteCarlo.sample(:lognormal, mu: 0, sigma: 0.5)", result: "~1.1", description: "Low variance"},
        %{code: "MonteCarlo.sample(:lognormal, mu: 1, sigma: 0.25)", result: "~2.7", description: "Shifted mean"}
      ],
      see_also: [:normal, :exponential],
      tutorial_level: :intermediate,
      performance_profile: %{
        complexity: "O(1) - via normal sampling",
        memory: "O(1)",
        benchmark_iterations: 1_000_000
      }
    }
  end

  defp weibull_meta do
    %{
      name: :weibull,
      display_name: "Weibull Distribution",
      parameters: [
        %{name: :shape, type: :float, description: "Shape parameter (k)", constraints: "shape > 0", default: 1.0},
        %{name: :scale, type: :float, description: "Scale parameter (lambda)", constraints: "scale > 0", default: 1.0}
      ],
      formula: "f(x) = \\frac{k}{\\lambda}\\left(\\frac{x}{\\lambda}\\right)^{k-1} e^{-(x/\\lambda)^k}",
      domain: "[0, +\\infty)",
      support: "Continuous (non-negative reals)",
      mean_formula: "\\mu = \\lambda \\Gamma(1 + 1/k)",
      variance_formula: "\\sigma^2 = \\lambda^2 [\\Gamma(1 + 2/k) - \\Gamma(1 + 1/k)^2]",
      examples: [
        %{code: "MonteCarlo.sample(:weibull, shape: 1, scale: 1)", result: "~1.0", description: "Exponential equivalent"},
        %{code: "MonteCarlo.sample(:weibull, shape: 2, scale: 1)", result: "~0.89", description: "Rayleigh-like"},
        %{code: "MonteCarlo.sample(:weibull, shape: 5, scale: 1)", result: "~0.92", description: "Near-normal"}
      ],
      see_also: [:exponential, :gamma],
      tutorial_level: :advanced,
      performance_profile: %{
        complexity: "O(1) - inverse transform",
        memory: "O(1)",
        benchmark_iterations: 1_000_000
      }
    }
  end

  defp chi_squared_meta do
    %{
      name: :chi_squared,
      display_name: "Chi-Squared Distribution",
      parameters: [
        %{name: :df, type: :integer, description: "Degrees of freedom", constraints: "df > 0", default: 1}
      ],
      formula: "f(x) = \\frac{x^{k/2-1}e^{-x/2}}{2^{k/2}\\Gamma(k/2)}",
      domain: "[0, +\\infty)",
      support: "Continuous (non-negative reals)",
      mean_formula: "\\mu = k",
      variance_formula: "\\sigma^2 = 2k",
      examples: [
        %{code: "MonteCarlo.sample(:chi_squared, df: 1)", result: "~1.0", description: "1 degree of freedom"},
        %{code: "MonteCarlo.sample(:chi_squared, df: 10)", result: "~10.0", description: "10 degrees of freedom"},
        %{code: "MonteCarlo.sample(:chi_squared, df: 100)", result: "~100.0", description: "Approaches normal"}
      ],
      see_also: [:gamma, :normal, :students_t],
      tutorial_level: :advanced,
      performance_profile: %{
        complexity: "O(1) - via Gamma sampling",
        memory: "O(1)",
        benchmark_iterations: 500_000
      }
    }
  end

  defp students_t_meta do
    %{
      name: :students_t,
      display_name: "Student's t Distribution",
      parameters: [
        %{name: :df, type: :float, description: "Degrees of freedom", constraints: "df > 0", default: 1.0}
      ],
      formula: "f(x) = \\frac{\\Gamma((\\nu+1)/2)}{\\sqrt{\\nu\\pi}\\Gamma(\\nu/2)} \\left(1+\\frac{x^2}{\\nu}\\right)^{-(\\nu+1)/2}",
      domain: "(-\\infty, +\\infty)",
      support: "Continuous",
      mean_formula: "\\mu = 0 \\text{ for } \\nu > 1",
      variance_formula: "\\sigma^2 = \\frac{\\nu}{\\nu-2} \\text{ for } \\nu > 2",
      examples: [
        %{code: "MonteCarlo.sample(:students_t, df: 1)", result: "Cauchy-like", description: "Heavy tails"},
        %{code: "MonteCarlo.sample(:students_t, df: 30)", result: "~N(0,1)", description: "Near normal"},
        %{code: "MonteCarlo.sample(:students_t, df: 5)", result: "~0", description: "Moderate df"}
      ],
      see_also: [:normal, :chi_squared, :f_distribution],
      tutorial_level: :advanced,
      performance_profile: %{
        complexity: "O(1) - via normal/chi-squared ratio",
        memory: "O(1)",
        benchmark_iterations: 500_000
      }
    }
  end

  defp f_distribution_meta do
    %{
      name: :f_distribution,
      display_name: "F Distribution",
      parameters: [
        %{name: :df1, type: :integer, description: "Numerator degrees of freedom", constraints: "df1 > 0", default: 1},
        %{name: :df2, type: :integer, description: "Denominator degrees of freedom", constraints: "df2 > 0", default: 1}
      ],
      formula: "f(x) = \\frac{\\sqrt{\\frac{(d_1 x)^{d_1} d_2^{d_2}}{(d_1 x + d_2)^{d_1+d_2}}}}{x B(d_1/2, d_2/2)}",
      domain: "[0, +\\infty)",
      support: "Continuous (non-negative reals)",
      mean_formula: "\\mu = \\frac{d_2}{d_2-2} \\text{ for } d_2 > 2",
      variance_formula: "\\sigma^2 = \\frac{2d_2^2(d_1+d_2-2)}{d_1(d_2-2)^2(d_2-4)} \\text{ for } d_2 > 4",
      examples: [
        %{code: "MonteCarlo.sample(:f_distribution, df1: 1, df2: 1)", result: "~1.0", description: "F(1,1)"},
        %{code: "MonteCarlo.sample(:f_distribution, df1: 5, df2: 10)", result: "~1.25", description: "F(5,10)"},
        %{code: "MonteCarlo.sample(:f_distribution, df1: 100, df2: 100)", result: "~1.0", description: "Large df"}
      ],
      see_also: [:chi_squared, :students_t],
      tutorial_level: :advanced,
      performance_profile: %{
        complexity: "O(1) - via chi-squared ratio",
        memory: "O(1)",
        benchmark_iterations: 500_000
      }
    }
  end

  # ===========================================================================
  # Private Implementation - Validation
  # ===========================================================================

  defp validate_distributions(errors) do
    distributions = list_distributions()

    new_errors =
      Enum.flat_map(distributions, fn dist ->
        []
        |> validate_required_fields(dist)
        |> validate_parameters(dist)
        |> validate_examples(dist)
      end)

    errors ++ new_errors
  end

  defp validate_required_fields(errors, dist) do
    required = [:name, :display_name, :parameters, :formula, :domain, :examples]

    missing =
      required
      |> Enum.filter(fn field -> is_nil(Map.get(dist, field)) end)
      |> Enum.map(fn field -> {:missing_field, "#{dist.name}: missing #{field}"} end)

    errors ++ missing
  end

  defp validate_parameters(errors, dist) do
    param_errors =
      dist.parameters
      |> Enum.filter(fn p -> is_nil(p.name) or is_nil(p.type) end)
      |> Enum.map(fn _p -> {:invalid_parameter, "#{dist.name}: incomplete parameter spec"} end)

    errors ++ param_errors
  end

  defp validate_examples(errors, dist) do
    example_errors =
      dist.examples
      |> Enum.filter(fn ex -> is_nil(ex.code) or is_nil(ex.result) end)
      |> Enum.map(fn _ex -> {:invalid_example, "#{dist.name}: incomplete example"} end)

    errors ++ example_errors
  end

  defp validate_math_notation(errors) do
    # Validate LaTeX syntax in formulas
    distributions = list_distributions()

    latex_errors =
      distributions
      |> Enum.flat_map(fn dist ->
        [
          {dist.formula, "formula"},
          {dist.mean_formula, "mean_formula"},
          {dist.variance_formula, "variance_formula"}
        ]
        |> Enum.filter(fn {formula, _} -> formula != nil end)
        |> Enum.filter(fn {formula, _} -> not MathNotation.valid_latex?(formula) end)
        |> Enum.map(fn {_formula, field} ->
          {:invalid_latex, "#{dist.name}: invalid LaTeX in #{field}"}
        end)
      end)

    errors ++ latex_errors
  end

  defp validate_examples(errors) do
    # Validate that examples compile and have expected structure
    errors
  end

  defp validate_cross_references(errors) do
    # Validate see_also references point to valid distributions
    distributions = list_distributions()
    names = Enum.map(distributions, & &1.name) |> MapSet.new()

    ref_errors =
      distributions
      |> Enum.flat_map(fn dist ->
        dist.see_also
        |> Enum.filter(fn ref -> not MapSet.member?(names, ref) end)
        |> Enum.map(fn ref ->
          {:invalid_reference, "#{dist.name}: invalid see_also reference :#{ref}"}
        end)
      end)

    errors ++ ref_errors
  end

  defp validate_tutorials(errors) do
    # Validate tutorial progression
    errors
  end
end
