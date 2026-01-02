defmodule PrismaticMonteCarlo.Distributions.Behaviours.Documentable do
  @moduledoc """
  Behavior defining auto-documentation capabilities for distributions.

  This behavior provides a contract for generating comprehensive documentation
  about distribution implementations, including mathematical properties,
  parameter constraints, usage examples, and related distributions.

  ## Callbacks

  Required:
  - `name/0` - Distribution name
  - `description/0` - Brief description
  - `parameters/0` - Parameter specifications
  - `formulas/0` - Mathematical formulas

  Optional:
  - `examples/0` - Usage examples
  - `related/0` - Related distributions
  - `references/0` - Academic/technical references
  - `implementation_notes/0` - Implementation details
  - `generate_docs/1` - Full documentation generator

  ## Documentation Format

  The generated documentation follows a standardized format suitable for:
  - Module @moduledoc strings
  - Markdown documentation
  - API reference generation
  - Interactive help systems

  ## Example

  ```elixir
  defmodule Normal do
    @behaviour PrismaticMonteCarlo.Distributions.Behaviours.Documentable

    @impl true
    def name, do: "Normal (Gaussian)"

    @impl true
    def description do
      "The normal distribution is a continuous probability distribution " <>
      "characterized by its bell-shaped curve. It is fundamental to statistics " <>
      "and arises naturally due to the Central Limit Theorem."
    end

    @impl true
    def parameters do
      [
        %{
          name: :mean,
          symbol: "mu",
          type: :float,
          domain: {:real, :neg_infinity, :infinity},
          default: 0.0,
          description: "Location parameter (center of distribution)"
        },
        %{
          name: :std,
          symbol: "sigma",
          type: :float,
          domain: {:positive, 0, :infinity},
          default: 1.0,
          description: "Scale parameter (spread of distribution)"
        }
      ]
    end

    @impl true
    def formulas do
      %{
        pdf: "f(x) = (1 / (sigma * sqrt(2*pi))) * exp(-0.5 * ((x - mu) / sigma)^2)",
        cdf: "F(x) = 0.5 * (1 + erf((x - mu) / (sigma * sqrt(2))))",
        mean: "E[X] = mu",
        variance: "Var(X) = sigma^2",
        mgf: "M(t) = exp(mu*t + 0.5*sigma^2*t^2)"
      }
    end
  end
  ```
  """

  @typedoc "Parameter specification"
  @type parameter_spec :: %{
          name: atom(),
          symbol: String.t(),
          type: :float | :integer | :positive_float | :probability,
          domain: domain_spec(),
          default: number() | nil,
          description: String.t()
        }

  @typedoc "Domain specification"
  @type domain_spec ::
          {:real, lower :: number() | :neg_infinity, upper :: number() | :infinity}
          | {:positive, lower :: number(), upper :: number() | :infinity}
          | {:non_negative, lower :: number(), upper :: number() | :infinity}
          | {:probability, 0, 1}
          | {:integer, lower :: integer(), upper :: integer() | :infinity}

  @typedoc "Formula collection"
  @type formulas :: %{
          optional(:pdf) => String.t(),
          optional(:cdf) => String.t(),
          optional(:quantile) => String.t(),
          optional(:mean) => String.t(),
          optional(:variance) => String.t(),
          optional(:skewness) => String.t(),
          optional(:kurtosis) => String.t(),
          optional(:mgf) => String.t(),
          optional(:characteristic) => String.t()
        }

  @typedoc "Usage example"
  @type example :: %{
          title: String.t(),
          code: String.t(),
          description: String.t()
        }

  @typedoc "Related distribution"
  @type related :: %{
          name: String.t(),
          relationship: String.t(),
          module: module() | nil
        }

  @typedoc "Academic reference"
  @type academic_reference :: %{
          authors: String.t(),
          title: String.t(),
          year: integer(),
          source: String.t(),
          url: String.t() | nil
        }

  @typedoc "Documentation output format"
  @type doc_format :: :markdown | :html | :plain | :moduledoc

  # ============================================================================
  # Required Callbacks
  # ============================================================================

  @doc """
  Returns the human-readable name of the distribution.
  """
  @callback name() :: String.t()

  @doc """
  Returns a brief description of the distribution.

  Should explain what the distribution represents and its primary use cases.
  """
  @callback description() :: String.t()

  @doc """
  Returns specifications for all distribution parameters.

  Each parameter includes name, mathematical symbol, type, valid domain,
  default value, and description.
  """
  @callback parameters() :: [parameter_spec()]

  @doc """
  Returns mathematical formulas for the distribution.

  Should include PDF/PMF, CDF, mean, variance, and other analytical expressions.
  Formulas use LaTeX-compatible notation where possible.
  """
  @callback formulas() :: formulas()

  # ============================================================================
  # Optional Callbacks
  # ============================================================================

  @doc """
  Returns usage examples demonstrating common use cases.
  """
  @callback examples() :: [example()]

  @doc """
  Returns related distributions and their relationships.
  """
  @callback related() :: [related()]

  @doc """
  Returns academic and technical references.
  """
  @callback references() :: [academic_reference()]

  @doc """
  Returns implementation notes and caveats.
  """
  @callback implementation_notes() :: String.t()

  @doc """
  Generates complete documentation in specified format.
  """
  @callback generate_docs(doc_format()) :: String.t()

  @optional_callbacks [
    examples: 0,
    related: 0,
    references: 0,
    implementation_notes: 0,
    generate_docs: 1
  ]

  # ============================================================================
  # Documentation Generators
  # ============================================================================

  @doc """
  Generate complete Markdown documentation for a distribution.
  """
  @spec generate_markdown(module()) :: String.t()
  @doc """
  Executes generate markdown.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_markdown(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_markdown(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_markdown(arg_3)
    result
  """
  def generate_markdown(module) do
    """
    # #{module.name()}

    #{module.description()}

    ## Parameters

    #{format_parameters_md(module.parameters())}

    ## Mathematical Formulas

    #{format_formulas_md(module.formulas())}

    #{format_examples_md(get_examples(module))}

    #{format_related_md(get_related(module))}

    #{format_implementation_notes_md(get_implementation_notes(module))}

    #{format_references_md(get_references(module))}
    """
  end

  @doc """
  Generate @moduledoc string for a distribution module.
  """
  @spec generate_moduledoc(module()) :: String.t()
  @doc """
  Executes generate moduledoc.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_moduledoc(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_moduledoc(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.generate_moduledoc(arg_3)
    result
  """
  def generate_moduledoc(module) do
    """
    #{module.description()}

    ## Parameters

    #{format_parameters_moduledoc(module.parameters())}

    ## Formulas

    #{format_formulas_moduledoc(module.formulas())}

    ## Examples

    #{format_examples_moduledoc(get_examples(module))}
    """
  end

  @doc """
  Generate a parameter table.
  """
  @spec format_parameter_table([parameter_spec()]) :: String.t()
  @doc """
  Executes format parameter table.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.format_parameter_table(%{})
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.format_parameter_table(%{})
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.format_parameter_table(%{})
    result
  """
  def format_parameter_table(params) do
    header = "| Name | Symbol | Type | Domain | Default | Description |\n"
    separator = "|------|--------|------|--------|---------|-------------|\n"

    rows =
      params
      |> Enum.map(&format_param_row/1)
      |> Enum.join("\n")

    header <> separator <> rows
  end

  @doc """
  Generate a quick reference card.
  """
  @spec quick_reference(module()) :: String.t()
  @doc """
  Executes quick reference.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.quick_reference(arg_1)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.quick_reference(arg_2)
    result

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.quick_reference(arg_3)
    result
  """
  def quick_reference(module) do
    params = module.parameters()
    formulas = module.formulas()

    param_list =
      params
      |> Enum.map(fn p -> "  #{p.name}: #{p.symbol}" end)
      |> Enum.join("\n")

    """
    #{module.name()}
    #{"=" |> String.duplicate(String.length(module.name()))}

    Parameters:
    #{param_list}

    Mean:     #{Map.get(formulas, :mean, "N/A")}
    Variance: #{Map.get(formulas, :variance, "N/A")}
    Support:  #{format_support(params)}
    """
  end

  @doc """
  Validate that a module implements all required documentation callbacks.
  """
  @spec validate_documentation(module()) :: :ok | {:error, [atom()]}
  @doc """
  Validates documentation given module.

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.validate_documentation(arg_1)
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.validate_documentation(arg_2)
    {:ok, validated}

    iex> PrismaticMonteCarlo.Distributions.Behaviours.Documentable.validate_documentation(arg_3)
    {:ok, validated}
  """
  def validate_documentation(module) do
    required = [:name, :description, :parameters, :formulas]

    missing =
      required
      |> Enum.reject(fn callback ->
        function_exported?(module, callback, 0)
      end)

    if missing == [] do
      :ok
    else
      {:error, missing}
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp format_parameters_md(params) do
    params
    |> Enum.map(fn p ->
      """
      ### `#{p.name}` (#{p.symbol})

      - **Type**: #{format_type(p.type)}
      - **Domain**: #{format_domain(p.domain)}
      - **Default**: #{p.default || "Required"}
      - **Description**: #{p.description}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_parameters_moduledoc(params) do
    params
    |> Enum.map(fn p ->
      "- `#{p.name}` (#{p.symbol}): #{p.description} [#{format_domain(p.domain)}]"
    end)
    |> Enum.join("\n")
  end

  defp format_formulas_md(formulas) do
    formulas
    |> Enum.map(fn {name, formula} ->
      "**#{format_formula_name(name)}**: `#{formula}`"
    end)
    |> Enum.join("\n\n")
  end

  defp format_formulas_moduledoc(formulas) do
    formulas
    |> Enum.map(fn {name, formula} ->
      "- #{format_formula_name(name)}: `#{formula}`"
    end)
    |> Enum.join("\n")
  end

  defp format_examples_md([]), do: ""

  defp format_examples_md(examples) do
    content =
      examples
      |> Enum.map(fn ex ->
        """
        ### #{ex.title}

        #{ex.description}

        ```elixir
        #{ex.code}
        ```
        """
      end)
      |> Enum.join("\n")

    "## Examples\n\n#{content}"
  end

  defp format_examples_moduledoc([]), do: "No examples available."

  defp format_examples_moduledoc(examples) do
    examples
    |> Enum.map(fn ex ->
      """
          # #{ex.title}
          #{ex.code}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_related_md([]), do: ""

  defp format_related_md(related) do
    content =
      related
      |> Enum.map(fn r ->
        "- **#{r.name}**: #{r.relationship}"
      end)
      |> Enum.join("\n")

    "## Related Distributions\n\n#{content}"
  end

  defp format_implementation_notes_md(nil), do: ""

  defp format_implementation_notes_md(notes) do
    "## Implementation Notes\n\n#{notes}"
  end

  defp format_references_md([]), do: ""

  defp format_references_md(refs) do
    content =
      refs
      |> Enum.with_index(1)
      |> Enum.map(fn {r, i} ->
        url_part = if r.url, do: " [Link](#{r.url})", else: ""
        "[#{i}] #{r.authors} (#{r.year}). *#{r.title}*. #{r.source}.#{url_part}"
      end)
      |> Enum.join("\n\n")

    "## References\n\n#{content}"
  end

  defp format_param_row(p) do
    "| #{p.name} | #{p.symbol} | #{format_type(p.type)} | #{format_domain(p.domain)} | #{p.default || "-"} | #{p.description} |"
  end

  defp format_type(:float), do: "Float"
  defp format_type(:integer), do: "Integer"
  defp format_type(:positive_float), do: "Float > 0"
  defp format_type(:probability), do: "Float [0,1]"
  defp format_type(other), do: inspect(other)

  defp format_domain({:real, :neg_infinity, :infinity}), do: "(-inf, +inf)"
  defp format_domain({:real, lower, :infinity}), do: "[#{lower}, +inf)"
  defp format_domain({:real, :neg_infinity, upper}), do: "(-inf, #{upper}]"
  defp format_domain({:real, lower, upper}), do: "[#{lower}, #{upper}]"
  defp format_domain({:positive, lower, :infinity}), do: "(#{lower}, +inf)"
  defp format_domain({:positive, lower, upper}), do: "(#{lower}, #{upper})"
  defp format_domain({:non_negative, lower, :infinity}), do: "[#{lower}, +inf)"
  defp format_domain({:probability, 0, 1}), do: "[0, 1]"
  defp format_domain({:integer, lower, :infinity}), do: "{#{lower}, #{lower + 1}, ...}"
  defp format_domain({:integer, lower, upper}), do: "{#{lower}, ..., #{upper}}"
  defp format_domain(other), do: inspect(other)

  defp format_formula_name(:pdf), do: "PDF"
  defp format_formula_name(:cdf), do: "CDF"
  defp format_formula_name(:quantile), do: "Quantile"
  defp format_formula_name(:mean), do: "Mean"
  defp format_formula_name(:variance), do: "Variance"
  defp format_formula_name(:skewness), do: "Skewness"
  defp format_formula_name(:kurtosis), do: "Kurtosis"
  defp format_formula_name(:mgf), do: "MGF"
  defp format_formula_name(:characteristic), do: "Characteristic Function"
  defp format_formula_name(other), do: to_string(other) |> String.capitalize()

  defp format_support(params) do
    # Try to infer support from parameters
    case Enum.find(params, fn p -> p.name in [:min, :a, :lower] end) do
      nil ->
        "(-inf, +inf)"

      lower_param ->
        upper_param = Enum.find(params, fn p -> p.name in [:max, :b, :upper] end)
        lower = lower_param.default || lower_param.name
        upper = if upper_param, do: upper_param.default || upper_param.name, else: "+inf"
        "[#{lower}, #{upper}]"
    end
  end

  defp get_examples(module) do
    if function_exported?(module, :examples, 0), do: module.examples(), else: []
  end

  defp get_related(module) do
    if function_exported?(module, :related, 0), do: module.related(), else: []
  end

  defp get_references(module) do
    if function_exported?(module, :references, 0), do: module.references(), else: []
  end

  defp get_implementation_notes(module) do
    if function_exported?(module, :implementation_notes, 0),
      do: module.implementation_notes(),
      else: nil
  end
end
