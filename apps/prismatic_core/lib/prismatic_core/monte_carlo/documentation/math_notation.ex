defmodule PrismaticCore.MonteCarlo.Documentation.MathNotation do
  @moduledoc """
  # Mathematical Notation System for Monte Carlo Documentation

  Provides LaTeX/KaTeX mathematical notation support with validation,
  symbol registry, and rendering helpers for Monte Carlo documentation.

  ## Overview

  This module standardizes mathematical notation across all Monte Carlo
  documentation, ensuring consistency and correctness in formulas.

  ## Features

  - **Symbol Registry** - Standard mathematical symbols and their LaTeX representations
  - **Formula Validation** - Validates LaTeX syntax before rendering
  - **Rendering Helpers** - Converts formulas to HTML with KaTeX/MathJax
  - **Greek Letters** - Standardized Greek letter usage
  - **Distribution Formulas** - Pre-built formula templates

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Documentation.MathNotation

  # Render a formula
  html = MathNotation.render_formula("f(x) = \\\\frac{1}{\\\\sigma\\\\sqrt{2\\\\pi}} e^{-\\\\frac{(x-\\\\mu)^2}{2\\\\sigma^2}}")

  # Validate LaTeX
  {:ok, :valid} = MathNotation.validate("\\\\alpha + \\\\beta")

  # Get symbol info
  MathNotation.symbol_info(:alpha)
  # => %{latex: "\\\\alpha", unicode: "a", description: "Shape parameter"}
  ```

  ## KaTeX Integration

  Formulas are rendered using KaTeX for fast, high-quality rendering:

  ```html
  <script src="https://cdn.jsdelivr.net/npm/katex@0.16.9/dist/katex.min.js"></script>
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/katex@0.16.9/dist/katex.min.css">
  ```

  ## Notation Standards

  | Category | LaTeX | Rendered | Usage |
  |----------|-------|----------|-------|
  | Mean | `\\mu` | u | Population mean |
  | Std Dev | `\\sigma` | o | Population standard deviation |
  | Variance | `\\sigma^2` | o^2 | Population variance |
  | Sample Mean | `\\bar{x}` | x | Sample mean |
  | Expectation | `E[X]` | E[X] | Expected value |
  """

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Symbol specification"
  @type symbol_spec :: %{
          latex: String.t(),
          unicode: String.t(),
          description: String.t(),
          category: atom()
        }

  @typedoc "Validation result"
  @type validation_result :: {:ok, :valid} | {:error, String.t()}

  # ===========================================================================
  # Symbol Registry
  # ===========================================================================

  @doc """
  Returns the complete symbol registry.

  The registry contains standard mathematical symbols used in
  probability and statistics.
  """
  @spec symbol_registry() :: %{atom() => symbol_spec()}
  def symbol_registry do
    %{
      # Greek Letters - Lowercase
      alpha: %{latex: "\\alpha", unicode: "\u03B1", description: "Shape parameter", category: :greek},
      beta: %{latex: "\\beta", unicode: "\u03B2", description: "Shape/scale parameter", category: :greek},
      gamma: %{latex: "\\gamma", unicode: "\u03B3", description: "Shape parameter", category: :greek},
      delta: %{latex: "\\delta", unicode: "\u03B4", description: "Small change", category: :greek},
      epsilon: %{latex: "\\epsilon", unicode: "\u03B5", description: "Small positive number", category: :greek},
      zeta: %{latex: "\\zeta", unicode: "\u03B6", description: "Riemann zeta function", category: :greek},
      eta: %{latex: "\\eta", unicode: "\u03B7", description: "Learning rate", category: :greek},
      theta: %{latex: "\\theta", unicode: "\u03B8", description: "Scale parameter", category: :greek},
      iota: %{latex: "\\iota", unicode: "\u03B9", description: "Imaginary unit", category: :greek},
      kappa: %{latex: "\\kappa", unicode: "\u03BA", description: "Concentration parameter", category: :greek},
      lambda: %{latex: "\\lambda", unicode: "\u03BB", description: "Rate parameter", category: :greek},
      mu: %{latex: "\\mu", unicode: "\u03BC", description: "Mean/location parameter", category: :greek},
      nu: %{latex: "\\nu", unicode: "\u03BD", description: "Degrees of freedom", category: :greek},
      xi: %{latex: "\\xi", unicode: "\u03BE", description: "Random variable", category: :greek},
      pi: %{latex: "\\pi", unicode: "\u03C0", description: "Pi constant", category: :greek},
      rho: %{latex: "\\rho", unicode: "\u03C1", description: "Correlation coefficient", category: :greek},
      sigma: %{latex: "\\sigma", unicode: "\u03C3", description: "Standard deviation", category: :greek},
      tau: %{latex: "\\tau", unicode: "\u03C4", description: "Scale/precision", category: :greek},
      upsilon: %{latex: "\\upsilon", unicode: "\u03C5", description: "Upsilon", category: :greek},
      phi: %{latex: "\\phi", unicode: "\u03C6", description: "CDF of normal", category: :greek},
      chi: %{latex: "\\chi", unicode: "\u03C7", description: "Chi-squared", category: :greek},
      psi: %{latex: "\\psi", unicode: "\u03C8", description: "Digamma function", category: :greek},
      omega: %{latex: "\\omega", unicode: "\u03C9", description: "Angular frequency", category: :greek},

      # Greek Letters - Uppercase
      Gamma_fn: %{latex: "\\Gamma", unicode: "\u0393", description: "Gamma function", category: :greek},
      Delta_op: %{latex: "\\Delta", unicode: "\u0394", description: "Change/difference", category: :greek},
      Theta_op: %{latex: "\\Theta", unicode: "\u0398", description: "Big-Theta notation", category: :greek},
      Lambda_op: %{latex: "\\Lambda", unicode: "\u039B", description: "Likelihood ratio", category: :greek},
      Xi_op: %{latex: "\\Xi", unicode: "\u039E", description: "Cascade matrix", category: :greek},
      Pi_op: %{latex: "\\Pi", unicode: "\u03A0", description: "Product", category: :greek},
      Sigma_op: %{latex: "\\Sigma", unicode: "\u03A3", description: "Summation", category: :greek},
      Phi_fn: %{latex: "\\Phi", unicode: "\u03A6", description: "Standard normal CDF", category: :greek},
      Psi_fn: %{latex: "\\Psi", unicode: "\u03A8", description: "Digamma function", category: :greek},
      Omega_set: %{latex: "\\Omega", unicode: "\u03A9", description: "Sample space", category: :greek},

      # Statistical Symbols
      expected_value: %{latex: "E[X]", unicode: "E[X]", description: "Expected value", category: :statistics},
      variance_op: %{latex: "\\text{Var}(X)", unicode: "Var(X)", description: "Variance", category: :statistics},
      covariance: %{latex: "\\text{Cov}(X,Y)", unicode: "Cov(X,Y)", description: "Covariance", category: :statistics},
      probability: %{latex: "P(X)", unicode: "P(X)", description: "Probability", category: :statistics},
      sample_mean: %{latex: "\\bar{x}", unicode: "x\u0304", description: "Sample mean", category: :statistics},
      sample_variance: %{latex: "s^2", unicode: "s\u00B2", description: "Sample variance", category: :statistics},
      correlation: %{latex: "\\rho_{XY}", unicode: "\u03C1_XY", description: "Correlation", category: :statistics},

      # Set Notation
      real_numbers: %{latex: "\\mathbb{R}", unicode: "\u211D", description: "Real numbers", category: :sets},
      integers: %{latex: "\\mathbb{Z}", unicode: "\u2124", description: "Integers", category: :sets},
      naturals: %{latex: "\\mathbb{N}", unicode: "\u2115", description: "Natural numbers", category: :sets},
      rationals: %{latex: "\\mathbb{Q}", unicode: "\u211A", description: "Rational numbers", category: :sets},
      element_of: %{latex: "\\in", unicode: "\u2208", description: "Element of", category: :sets},
      not_element: %{latex: "\\notin", unicode: "\u2209", description: "Not element of", category: :sets},
      subset: %{latex: "\\subset", unicode: "\u2282", description: "Proper subset", category: :sets},
      subseteq: %{latex: "\\subseteq", unicode: "\u2286", description: "Subset or equal", category: :sets},
      union: %{latex: "\\cup", unicode: "\u222A", description: "Union", category: :sets},
      intersection: %{latex: "\\cap", unicode: "\u2229", description: "Intersection", category: :sets},
      empty_set: %{latex: "\\emptyset", unicode: "\u2205", description: "Empty set", category: :sets},

      # Operators
      infinity: %{latex: "\\infty", unicode: "\u221E", description: "Infinity", category: :operators},
      partial: %{latex: "\\partial", unicode: "\u2202", description: "Partial derivative", category: :operators},
      nabla: %{latex: "\\nabla", unicode: "\u2207", description: "Gradient", category: :operators},
      integral: %{latex: "\\int", unicode: "\u222B", description: "Integral", category: :operators},
      sum: %{latex: "\\sum", unicode: "\u2211", description: "Summation", category: :operators},
      product: %{latex: "\\prod", unicode: "\u220F", description: "Product", category: :operators},
      sqrt: %{latex: "\\sqrt{}", unicode: "\u221A", description: "Square root", category: :operators},
      approx: %{latex: "\\approx", unicode: "\u2248", description: "Approximately equal", category: :operators},
      equiv: %{latex: "\\equiv", unicode: "\u2261", description: "Equivalent", category: :operators},
      proportional: %{latex: "\\propto", unicode: "\u221D", description: "Proportional to", category: :operators},

      # Distribution-Specific
      pdf: %{latex: "f(x)", unicode: "f(x)", description: "Probability density function", category: :distributions},
      pmf: %{latex: "P(X=k)", unicode: "P(X=k)", description: "Probability mass function", category: :distributions},
      cdf: %{latex: "F(x)", unicode: "F(x)", description: "Cumulative distribution function", category: :distributions},
      quantile: %{latex: "Q(p)", unicode: "Q(p)", description: "Quantile function", category: :distributions},
      mgf: %{latex: "M_X(t)", unicode: "M_X(t)", description: "Moment generating function", category: :distributions},
      cf: %{latex: "\\varphi_X(t)", unicode: "\u03C6_X(t)", description: "Characteristic function", category: :distributions}
    }
  end

  @doc """
  Returns information about a specific symbol.
  """
  @spec symbol_info(atom()) :: symbol_spec() | nil
  @doc """
  Executes symbol info.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.symbol_info(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.symbol_info(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.symbol_info(arg_3)
    result
  """
  def symbol_info(symbol) do
    Map.get(symbol_registry(), symbol)
  end

  @doc """
  Returns all symbols in a given category.
  """
  @spec symbols_by_category(atom()) :: [symbol_spec()]
  @doc """
  Executes symbols by category.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.symbols_by_category(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.symbols_by_category(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.symbols_by_category(arg_3)
    result
  """
  def symbols_by_category(category) do
    symbol_registry()
    |> Enum.filter(fn {_key, spec} -> spec.category == category end)
    |> Enum.map(fn {key, spec} -> Map.put(spec, :name, key) end)
  end

  # ===========================================================================
  # Formula Validation
  # ===========================================================================

  @doc """
  Validates LaTeX formula syntax.

  Checks for:
  - Balanced braces and brackets
  - Valid command names
  - Proper escaping

  ## Examples

      iex> MathNotation.valid_latex?("\\\\frac{a}{b}")
      true

      iex> MathNotation.valid_latex?("\\\\frac{a}{b")
      false
  """
  @spec valid_latex?(String.t()) :: boolean()
  def valid_latex?(formula) when is_binary(formula) do
    case validate(formula) do
      {:ok, :valid} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Validates LaTeX formula and returns detailed errors.
  """
  @spec validate(String.t()) :: validation_result()
  @doc """
  Executes validate.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.validate(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.validate(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.validate(arg_3)
    result
  """
  def validate(formula) when is_binary(formula) do
    with :ok <- validate_balanced_braces(formula),
         :ok <- validate_balanced_brackets(formula),
         :ok <- validate_commands(formula) do
      {:ok, :valid}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_balanced_braces(formula) do
    count =
      formula
      |> String.graphemes()
      |> Enum.reduce(0, fn
        "{", acc -> acc + 1
        "}", acc -> acc - 1
        _, acc -> acc
      end)

    if count == 0 do
      :ok
    else
      {:error, "Unbalanced braces: #{count} unclosed"}
    end
  end

  defp validate_balanced_brackets(formula) do
    count =
      formula
      |> String.graphemes()
      |> Enum.reduce(0, fn
        "[", acc -> acc + 1
        "]", acc -> acc - 1
        _, acc -> acc
      end)

    if count == 0 do
      :ok
    else
      {:error, "Unbalanced brackets: #{count} unclosed"}
    end
  end

  defp validate_commands(formula) do
    # Extract all backslash commands
    commands =
      Regex.scan(~r/\\([a-zA-Z]+)/, formula)
      |> Enum.map(fn [_, cmd] -> cmd end)
      |> Enum.uniq()

    # Known valid commands
    valid_commands = MapSet.new([
      "frac", "sqrt", "sum", "prod", "int", "partial",
      "alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta",
      "iota", "kappa", "lambda", "mu", "nu", "xi", "pi", "rho", "sigma",
      "tau", "upsilon", "phi", "chi", "psi", "omega",
      "Gamma", "Delta", "Theta", "Lambda", "Xi", "Pi", "Sigma", "Phi", "Psi", "Omega",
      "infty", "partial", "nabla", "approx", "equiv", "propto",
      "in", "notin", "subset", "subseteq", "cup", "cap", "emptyset",
      "mathbb", "mathrm", "text", "bar", "hat", "tilde", "vec", "dot",
      "left", "right", "big", "Big", "bigg", "Bigg",
      "log", "ln", "exp", "sin", "cos", "tan", "cot", "sec", "csc",
      "lim", "max", "min", "sup", "inf", "det", "arg",
      "cdot", "times", "div", "pm", "mp", "leq", "geq", "neq",
      "quad", "qquad", "hspace", "vspace",
      "begin", "end", "array", "matrix", "bmatrix", "pmatrix",
      "varphi", "varepsilon", "varrho", "varsigma"
    ])

    invalid = Enum.reject(commands, &MapSet.member?(valid_commands, &1))

    if invalid == [] do
      :ok
    else
      {:error, "Unknown commands: #{Enum.join(invalid, ", ")}"}
    end
  end

  # ===========================================================================
  # Formula Rendering
  # ===========================================================================

  @doc """
  Renders LaTeX formula to HTML using KaTeX.

  ## Options

  - `:display_mode` - Render in display mode (default: false)
  - `:throw_on_error` - Throw on parse error (default: false)
  - `:renderer` - :katex or :mathjax (default: :katex)

  ## Examples

      MathNotation.render_formula("\\\\frac{a}{b}")
      # => "<span class=\"katex\">...</span>"

      MathNotation.render_formula("\\\\sum_{i=1}^{n} x_i", display_mode: true)
      # => "<span class=\"katex-display\">...</span>"
  """
  @spec render_formula(String.t(), keyword()) :: String.t()
  @doc """
  Executes render formula.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.render_formula(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.render_formula(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.render_formula(arg_3, arg_3)
    result
  """
  def render_formula(formula, opts \\ []) do
    display_mode = Keyword.get(opts, :display_mode, false)
    renderer = Keyword.get(opts, :renderer, :katex)

    case renderer do
      :katex -> render_katex(formula, display_mode)
      :mathjax -> render_mathjax(formula, display_mode)
    end
  end

  defp render_katex(formula, display_mode) do
    escaped = escape_html(formula)

    if display_mode do
      ~s|<span class="katex-display" data-formula="#{escaped}">$$#{escaped}$$</span>|
    else
      ~s|<span class="katex" data-formula="#{escaped}">$#{escaped}$</span>|
    end
  end

  defp render_mathjax(formula, display_mode) do
    escaped = escape_html(formula)

    if display_mode do
      ~s|<div class="mathjax-display">\\[#{escaped}\\]</div>|
    else
      ~s|<span class="mathjax-inline">\\(#{escaped}\\)</span>|
    end
  end

  defp escape_html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end

  # ===========================================================================
  # Formula Templates
  # ===========================================================================

  @doc """
  Returns pre-built formula templates for common distributions.
  """
  @spec formula_template(atom()) :: String.t()
  @doc """
  Executes formula template.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.formula_template(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.formula_template(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.formula_template(arg_3)
    result
  """
  def formula_template(distribution) do
    templates()[distribution]
  end

  @doc """
  Returns all formula templates.
  """
  @spec templates() :: %{atom() => String.t()}
  def templates do
    %{
      # Continuous Distributions
      uniform: "f(x) = \\frac{1}{b - a}, \\quad a \\leq x \\leq b",

      normal: "f(x) = \\frac{1}{\\sigma\\sqrt{2\\pi}} \\exp\\left(-\\frac{(x-\\mu)^2}{2\\sigma^2}\\right)",

      standard_normal: "\\phi(z) = \\frac{1}{\\sqrt{2\\pi}} e^{-z^2/2}",

      beta: "f(x) = \\frac{x^{\\alpha-1}(1-x)^{\\beta-1}}{B(\\alpha, \\beta)}, \\quad 0 < x < 1",

      exponential: "f(x) = \\lambda e^{-\\lambda x}, \\quad x \\geq 0",

      gamma: "f(x) = \\frac{x^{k-1}e^{-x/\\theta}}{\\theta^k \\Gamma(k)}, \\quad x > 0",

      lognormal: "f(x) = \\frac{1}{x\\sigma\\sqrt{2\\pi}} \\exp\\left(-\\frac{(\\ln x - \\mu)^2}{2\\sigma^2}\\right)",

      weibull: "f(x) = \\frac{k}{\\lambda}\\left(\\frac{x}{\\lambda}\\right)^{k-1} e^{-(x/\\lambda)^k}",

      chi_squared: "f(x) = \\frac{x^{k/2-1}e^{-x/2}}{2^{k/2}\\Gamma(k/2)}",

      students_t: "f(x) = \\frac{\\Gamma((\\nu+1)/2)}{\\sqrt{\\nu\\pi}\\Gamma(\\nu/2)} \\left(1+\\frac{x^2}{\\nu}\\right)^{-(\\nu+1)/2}",

      f_distribution: "f(x) = \\frac{\\sqrt{\\frac{(d_1 x)^{d_1} d_2^{d_2}}{(d_1 x + d_2)^{d_1+d_2}}}}{x B(d_1/2, d_2/2)}",

      cauchy: "f(x) = \\frac{1}{\\pi\\gamma\\left[1 + \\left(\\frac{x-x_0}{\\gamma}\\right)^2\\right]}",

      # Discrete Distributions
      bernoulli: "P(X=k) = p^k(1-p)^{1-k}, \\quad k \\in \\{0, 1\\}",

      binomial: "P(X=k) = \\binom{n}{k} p^k (1-p)^{n-k}",

      poisson: "P(X=k) = \\frac{\\lambda^k e^{-\\lambda}}{k!}",

      geometric: "P(X=k) = (1-p)^{k-1}p",

      negative_binomial: "P(X=k) = \\binom{k+r-1}{k} (1-p)^r p^k",

      hypergeometric: "P(X=k) = \\frac{\\binom{K}{k}\\binom{N-K}{n-k}}{\\binom{N}{n}}",

      # Statistical Functions
      beta_function: "B(\\alpha, \\beta) = \\frac{\\Gamma(\\alpha)\\Gamma(\\beta)}{\\Gamma(\\alpha+\\beta)}",

      gamma_function: "\\Gamma(n) = (n-1)! = \\int_0^\\infty x^{n-1}e^{-x}dx",

      error_function: "\\text{erf}(x) = \\frac{2}{\\sqrt{\\pi}} \\int_0^x e^{-t^2} dt",

      # Moments and Expectations
      expectation: "E[X] = \\int_{-\\infty}^{\\infty} x f(x) dx",

      variance: "\\text{Var}(X) = E[(X - \\mu)^2] = E[X^2] - (E[X])^2",

      covariance: "\\text{Cov}(X,Y) = E[(X-\\mu_X)(Y-\\mu_Y)]",

      correlation: "\\rho_{XY} = \\frac{\\text{Cov}(X,Y)}{\\sigma_X \\sigma_Y}",

      # Risk Metrics
      var_formula: "\\text{VaR}_\\alpha = -\\inf\\{x : F_X(x) \\geq \\alpha\\}",

      cvar_formula: "\\text{CVaR}_\\alpha = E[X | X \\leq \\text{VaR}_\\alpha]",

      sharpe_ratio: "S = \\frac{E[R] - R_f}{\\sigma_R}"
    }
  end

  # ===========================================================================
  # Utility Functions
  # ===========================================================================

  @doc """
  Converts a formula to inline display format.
  """
  @spec inline(String.t()) :: String.t()
  @doc """
  Executes inline.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.inline(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.inline(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.inline(arg_3)
    result
  """
  def inline(formula) do
    "$#{formula}$"
  end

  @doc """
  Converts a formula to display/block format.
  """
  @spec display(String.t()) :: String.t()
  @doc """
  Executes display.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.display(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.display(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.display(arg_3)
    result
  """
  def display(formula) do
    "$$#{formula}$$"
  end

  @doc """
  Wraps text in \\text{} command for proper rendering.
  """
  @spec text(String.t()) :: String.t()
  @doc """
  Executes text.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.text(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.text(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.text(arg_3)
    result
  """
  def text(content) do
    "\\text{#{content}}"
  end

  @doc """
  Creates a fraction.
  """
  @spec frac(String.t(), String.t()) :: String.t()
  def frac(numerator, denominator) do
    "\\frac{#{numerator}}{#{denominator}}"
  end

  @doc """
  Creates a sum notation.
  """
  @spec sum(String.t(), String.t(), String.t()) :: String.t()
  @doc """
  Executes sum.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.sum(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.sum(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.sum(arg_3, arg_3, arg_3)
    result
  """
  def sum(variable, from, to) do
    "\\sum_{#{variable}=#{from}}^{#{to}}"
  end

  @doc """
  Creates an integral notation.
  """
  @spec integral(String.t(), String.t()) :: String.t()
  @doc """
  Executes integral.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.integral(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.integral(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.integral(arg_3, arg_3)
    result
  """
  def integral(from, to) do
    "\\int_{#{from}}^{#{to}}"
  end

  @doc """
  Creates a square root.
  """
  @spec sqrt(String.t()) :: String.t()
  @doc """
  Executes sqrt.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.sqrt(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.sqrt(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.sqrt(arg_3)
    result
  """
  def sqrt(content) do
    "\\sqrt{#{content}}"
  end

  @doc """
  Creates an exponent.
  """
  @spec exp(String.t(), String.t()) :: String.t()
  @doc """
  Executes exp.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.exp(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.exp(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.exp(arg_3, arg_3)
    result
  """
  def exp(base, exponent) do
    "#{base}^{#{exponent}}"
  end

  @doc """
  Creates a subscript.
  """
  @spec subscript(String.t(), String.t()) :: String.t()
  @doc """
  Executes subscript.

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.subscript(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.subscript(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.MathNotation.subscript(arg_3, arg_3)
    result
  """
  def subscript(base, sub) do
    "#{base}_{#{sub}}"
  end
end
