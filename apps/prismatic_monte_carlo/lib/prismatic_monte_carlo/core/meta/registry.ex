defmodule PrismaticMonteCarlo.Core.Meta.Registry do
  @moduledoc """
  Registry of all distributions with metadata.

  Self-describing, introspectable distribution registry providing:
  - Complete distribution catalog with metadata
  - Type-based filtering (continuous, discrete, multivariate, circular)
  - Parameter introspection
  - Module resolution
  - Runtime discovery capabilities

  ## Usage

      iex> Registry.list_all()
      [:uniform, :normal, :exponential, ...]

      iex> Registry.get(:normal)
      %{module: PrismaticMonteCarlo.Distributions.Normal, type: :continuous, params: [:mean, :std], ...}

      iex> Registry.continuous()
      [:uniform, :normal, :exponential, :gamma, ...]

  ## Distribution Categories

  - **Continuous**: Uniform, Normal, Exponential, Gamma, Beta, LogNormal, etc.
  - **Discrete**: Bernoulli, Binomial, Poisson, Geometric, NegativeBinomial, etc.
  - **Multivariate**: Multinomial, Dirichlet
  - **Circular**: VonMises
  - **Heavy-tailed**: Cauchy, Pareto, Zipf

  ## Extensibility

  New distributions can be registered at runtime using `register/3`.
  """

  @typedoc "Distribution name atom"
  @type distribution_name :: atom()

  @typedoc "Distribution type category"
  @type distribution_type :: :continuous | :discrete | :multivariate | :circular

  @typedoc "Distribution metadata map"
  @type distribution_meta :: %{
          module: module(),
          type: distribution_type(),
          params: [atom()],
          description: String.t(),
          support: {number() | :neg_infinity, number() | :infinity},
          constraints: keyword()
        }

  # ============================================================================
  # Distribution Registry
  # ============================================================================

  @distributions %{
    # Continuous Distributions
    uniform: %{
      module: PrismaticMonteCarlo.Distributions.Uniform,
      type: :continuous,
      params: [:min, :max],
      description: "Uniform distribution over [min, max]",
      support: {:param, :param},
      constraints: [min: :any, max: {:gt, :min}]
    },
    normal: %{
      module: PrismaticMonteCarlo.Distributions.Normal,
      type: :continuous,
      params: [:mean, :std],
      description: "Gaussian/Normal distribution with mean and standard deviation",
      support: {:neg_infinity, :infinity},
      constraints: [mean: :any, std: {:gt, 0}]
    },
    exponential: %{
      module: PrismaticMonteCarlo.Distributions.Exponential,
      type: :continuous,
      params: [:rate],
      description: "Exponential distribution with rate parameter (lambda)",
      support: {0, :infinity},
      constraints: [rate: {:gt, 0}]
    },
    gamma: %{
      module: PrismaticMonteCarlo.Distributions.Gamma,
      type: :continuous,
      params: [:shape, :scale],
      description: "Gamma distribution with shape (k) and scale (theta)",
      support: {0, :infinity},
      constraints: [shape: {:gt, 0}, scale: {:gt, 0}]
    },
    beta: %{
      module: PrismaticMonteCarlo.Distributions.Beta,
      type: :continuous,
      params: [:alpha, :beta],
      description: "Beta distribution on [0, 1] with shape parameters",
      support: {0, 1},
      constraints: [alpha: {:gt, 0}, beta: {:gt, 0}]
    },
    log_normal: %{
      module: PrismaticMonteCarlo.Distributions.LogNormal,
      type: :continuous,
      params: [:mu, :sigma],
      description: "Log-normal distribution (exp of normal)",
      support: {0, :infinity},
      constraints: [mu: :any, sigma: {:gt, 0}]
    },
    weibull: %{
      module: PrismaticMonteCarlo.Distributions.Weibull,
      type: :continuous,
      params: [:shape, :scale],
      description: "Weibull distribution for reliability analysis",
      support: {0, :infinity},
      constraints: [shape: {:gt, 0}, scale: {:gt, 0}]
    },
    cauchy: %{
      module: PrismaticMonteCarlo.Distributions.Cauchy,
      type: :continuous,
      params: [:location, :scale],
      description: "Cauchy distribution (heavy-tailed, no mean)",
      support: {:neg_infinity, :infinity},
      constraints: [location: :any, scale: {:gt, 0}]
    },
    pareto: %{
      module: PrismaticMonteCarlo.Distributions.Pareto,
      type: :continuous,
      params: [:scale, :shape],
      description: "Pareto distribution (power-law tail)",
      support: {:param, :infinity},
      constraints: [scale: {:gt, 0}, shape: {:gt, 0}]
    },
    chi_squared: %{
      module: PrismaticMonteCarlo.Distributions.ChiSquared,
      type: :continuous,
      params: [:df],
      description: "Chi-squared distribution with degrees of freedom",
      support: {0, :infinity},
      constraints: [df: {:gt, 0}]
    },
    student_t: %{
      module: PrismaticMonteCarlo.Distributions.StudentT,
      type: :continuous,
      params: [:df],
      description: "Student's t-distribution with degrees of freedom",
      support: {:neg_infinity, :infinity},
      constraints: [df: {:gt, 0}]
    },
    f_distribution: %{
      module: PrismaticMonteCarlo.Distributions.FDistribution,
      type: :continuous,
      params: [:df1, :df2],
      description: "F-distribution with numerator and denominator df",
      support: {0, :infinity},
      constraints: [df1: {:gt, 0}, df2: {:gt, 0}]
    },
    triangular: %{
      module: PrismaticMonteCarlo.Distributions.Triangular,
      type: :continuous,
      params: [:min, :mode, :max],
      description: "Triangular distribution with peak at mode",
      support: {:param, :param},
      constraints: [min: :any, mode: {:between, :min, :max}, max: {:gt, :min}]
    },
    laplace: %{
      module: PrismaticMonteCarlo.Distributions.Laplace,
      type: :continuous,
      params: [:location, :scale],
      description: "Laplace (double exponential) distribution",
      support: {:neg_infinity, :infinity},
      constraints: [location: :any, scale: {:gt, 0}]
    },
    gumbel: %{
      module: PrismaticMonteCarlo.Distributions.Gumbel,
      type: :continuous,
      params: [:location, :scale],
      description: "Gumbel distribution for extreme value modeling",
      support: {:neg_infinity, :infinity},
      constraints: [location: :any, scale: {:gt, 0}]
    },

    # Discrete Distributions
    bernoulli: %{
      module: PrismaticMonteCarlo.Distributions.Bernoulli,
      type: :discrete,
      params: [:p],
      description: "Bernoulli distribution (single trial, p = success probability)",
      support: {0, 1},
      constraints: [p: {:in, 0, 1}]
    },
    binomial: %{
      module: PrismaticMonteCarlo.Distributions.Binomial,
      type: :discrete,
      params: [:n, :p],
      description: "Binomial distribution (n trials, p = success probability)",
      support: {0, :param},
      constraints: [n: {:integer, {:gt, 0}}, p: {:in, 0, 1}]
    },
    poisson: %{
      module: PrismaticMonteCarlo.Distributions.Poisson,
      type: :discrete,
      params: [:lambda],
      description: "Poisson distribution with rate parameter lambda",
      support: {0, :infinity},
      constraints: [lambda: {:gt, 0}]
    },
    geometric: %{
      module: PrismaticMonteCarlo.Distributions.Geometric,
      type: :discrete,
      params: [:p],
      description: "Geometric distribution (trials until first success)",
      support: {1, :infinity},
      constraints: [p: {:in, 0, 1}]
    },
    negative_binomial: %{
      module: PrismaticMonteCarlo.Distributions.NegativeBinomial,
      type: :discrete,
      params: [:r, :p],
      description: "Negative binomial (trials until r successes)",
      support: {0, :infinity},
      constraints: [r: {:gt, 0}, p: {:in, 0, 1}]
    },
    hypergeometric: %{
      module: PrismaticMonteCarlo.Distributions.Hypergeometric,
      type: :discrete,
      params: [:population, :successes, :draws],
      description: "Hypergeometric distribution (sampling without replacement)",
      support: {0, :param},
      constraints: [
        population: {:integer, {:gt, 0}},
        successes: {:integer, {:between, 0, :population}},
        draws: {:integer, {:between, 0, :population}}
      ]
    },
    zipf: %{
      module: PrismaticMonteCarlo.Distributions.Zipf,
      type: :discrete,
      params: [:s, :n],
      description: "Zipf distribution (power-law rank distribution)",
      support: {1, :param},
      constraints: [s: {:gt, 0}, n: {:integer, {:gt, 0}}]
    },

    # Multivariate Distributions
    multinomial: %{
      module: PrismaticMonteCarlo.Distributions.Multinomial,
      type: :multivariate,
      params: [:n, :probs],
      description: "Multinomial distribution (multi-category trials)",
      support: {:vector, {0, :param}},
      constraints: [n: {:integer, {:gt, 0}}, probs: {:probability_vector}]
    },
    dirichlet: %{
      module: PrismaticMonteCarlo.Distributions.Dirichlet,
      type: :multivariate,
      params: [:alpha],
      description: "Dirichlet distribution (distribution over probability vectors)",
      support: {:simplex},
      constraints: [alpha: {:positive_vector}]
    },

    # Circular Distributions
    von_mises: %{
      module: PrismaticMonteCarlo.Distributions.VonMises,
      type: :circular,
      params: [:mu, :kappa],
      description: "Von Mises distribution (circular/directional data)",
      support: {:neg_pi, :pi},
      constraints: [mu: {:in, -:math.pi(), :math.pi()}, kappa: {:gte, 0}]
    }
  }

  # Runtime extension storage
  @runtime_registry_key :prismatic_monte_carlo_runtime_distributions

  # ============================================================================
  # Public API - Listing
  # ============================================================================

  @doc """
  List all registered distribution names.

  ## Examples

      iex> Registry.list_all() |> length()
      25

      iex> :normal in Registry.list_all()
      true
  """
  @spec list_all() :: [distribution_name()]
  def list_all do
    Map.keys(all_distributions())
  end

  @doc """
  List distributions by type category.

  ## Parameters

  - `type` - One of `:continuous`, `:discrete`, `:multivariate`, `:circular`

  ## Examples

      iex> Registry.list_by_type(:continuous) |> length() >= 15
      true

      iex> Registry.list_by_type(:discrete) |> length() >= 7
      true
  """
  @spec list_by_type(distribution_type()) :: [distribution_name()]
  def list_by_type(type) do
    all_distributions()
    |> Enum.filter(fn {_k, v} -> v.type == type end)
    |> Enum.map(&elem(&1, 0))
  end

  @doc """
  List all continuous distributions.

  ## Examples

      iex> :normal in Registry.continuous()
      true

      iex> :bernoulli in Registry.continuous()
      false
  """
  @spec continuous() :: [distribution_name()]
  def continuous, do: list_by_type(:continuous)

  @doc """
  List all discrete distributions.

  ## Examples

      iex> :poisson in Registry.discrete()
      true
  """
  @spec discrete() :: [distribution_name()]
  def discrete, do: list_by_type(:discrete)

  @doc """
  List all multivariate distributions.

  ## Examples

      iex> :dirichlet in Registry.multivariate()
      true
  """
  @spec multivariate() :: [distribution_name()]
  def multivariate, do: list_by_type(:multivariate)

  @doc """
  List all circular distributions.

  ## Examples

      iex> :von_mises in Registry.circular()
      true
  """
  @spec circular() :: [distribution_name()]
  def circular, do: list_by_type(:circular)

  # ============================================================================
  # Public API - Retrieval
  # ============================================================================

  @doc """
  Get full metadata for a distribution.

  ## Parameters

  - `name` - Distribution name atom

  ## Returns

  - Distribution metadata map or `nil` if not found

  ## Examples

      iex> meta = Registry.get(:normal)
      iex> meta.type
      :continuous

      iex> meta.params
      [:mean, :std]
  """
  @spec get(distribution_name()) :: distribution_meta() | nil
  def get(name), do: Map.get(all_distributions(), name)

  @doc """
  Get the module implementing a distribution.

  ## Examples

      iex> Registry.module_for(:normal)
      PrismaticMonteCarlo.Distributions.Normal

      iex> Registry.module_for(:nonexistent)
      nil
  """
  @spec module_for(distribution_name()) :: module() | nil
  def module_for(name) do
    case get(name) do
      %{module: m} -> m
      nil -> nil
    end
  end

  @doc """
  Get the required parameters for a distribution.

  ## Examples

      iex> Registry.params_for(:normal)
      [:mean, :std]

      iex> Registry.params_for(:triangular)
      [:min, :mode, :max]
  """
  @spec params_for(distribution_name()) :: [atom()] | nil
  def params_for(name) do
    case get(name) do
      %{params: p} -> p
      nil -> nil
    end
  end

  @doc """
  Get the type category for a distribution.

  ## Examples

      iex> Registry.type_for(:normal)
      :continuous

      iex> Registry.type_for(:poisson)
      :discrete
  """
  @spec type_for(distribution_name()) :: distribution_type() | nil
  def type_for(name) do
    case get(name) do
      %{type: t} -> t
      nil -> nil
    end
  end

  @doc """
  Get the description for a distribution.

  ## Examples

      iex> Registry.description_for(:normal)
      "Gaussian/Normal distribution with mean and standard deviation"
  """
  @spec description_for(distribution_name()) :: String.t() | nil
  def description_for(name) do
    case get(name) do
      %{description: d} -> d
      nil -> nil
    end
  end

  @doc """
  Get the support (valid range) for a distribution.

  ## Examples

      iex> Registry.support_for(:normal)
      {:neg_infinity, :infinity}

      iex> Registry.support_for(:beta)
      {0, 1}
  """
  @spec support_for(distribution_name()) :: {term(), term()} | nil
  def support_for(name) do
    case get(name) do
      %{support: s} -> s
      nil -> nil
    end
  end

  @doc """
  Get parameter constraints for a distribution.

  ## Examples

      iex> Registry.constraints_for(:normal)
      [mean: :any, std: {:gt, 0}]
  """
  @spec constraints_for(distribution_name()) :: keyword() | nil
  def constraints_for(name) do
    case get(name) do
      %{constraints: c} -> c
      nil -> nil
    end
  end

  # ============================================================================
  # Public API - Search and Filter
  # ============================================================================

  @doc """
  Search distributions by keyword in name or description.

  ## Examples

      iex> Registry.search("normal") |> length()
      2  # normal and log_normal

      iex> Registry.search("exponential") |> Enum.member?(:exponential)
      true
  """
  @spec search(String.t()) :: [distribution_name()]
  def search(keyword) do
    keyword_lower = String.downcase(keyword)

    all_distributions()
    |> Enum.filter(fn {name, meta} ->
      name_str = Atom.to_string(name)
      desc = Map.get(meta, :description, "")

      String.contains?(String.downcase(name_str), keyword_lower) or
        String.contains?(String.downcase(desc), keyword_lower)
    end)
    |> Enum.map(&elem(&1, 0))
  end

  @doc """
  Filter distributions by predicate function.

  ## Examples

      iex> Registry.filter(fn _name, meta -> meta.type == :discrete end)
      [:bernoulli, :binomial, :poisson, :geometric, :negative_binomial, :hypergeometric, :zipf]
  """
  @spec filter((distribution_name(), distribution_meta() -> boolean())) :: [distribution_name()]
  def filter(predicate) when is_function(predicate, 2) do
    all_distributions()
    |> Enum.filter(fn {name, meta} -> predicate.(name, meta) end)
    |> Enum.map(&elem(&1, 0))
  end

  @doc """
  Check if a distribution exists in the registry.

  ## Examples

      iex> Registry.exists?(:normal)
      true

      iex> Registry.exists?(:made_up)
      false
  """
  @spec exists?(distribution_name()) :: boolean()
  def exists?(name) do
    Map.has_key?(all_distributions(), name)
  end

  # ============================================================================
  # Public API - Runtime Registration
  # ============================================================================

  @doc """
  Register a new distribution at runtime.

  ## Parameters

  - `name` - Distribution name atom
  - `module` - Module implementing the distribution
  - `opts` - Options including:
    - `:type` - Distribution type (required)
    - `:params` - List of parameter names (required)
    - `:description` - Human-readable description
    - `:support` - Valid range tuple
    - `:constraints` - Parameter constraints keyword list

  ## Examples

      iex> Registry.register(:custom, MyApp.CustomDist,
      ...>   type: :continuous,
      ...>   params: [:alpha, :beta],
      ...>   description: "Custom distribution"
      ...> )
      :ok

      iex> Registry.exists?(:custom)
      true
  """
  @spec register(distribution_name(), module(), keyword()) :: :ok | {:error, term()}
  def register(name, module, opts) when is_atom(name) and is_atom(module) do
    with {:ok, type} <- validate_type(Map.get(opts, :type)),
         {:ok, params} <- validate_params_list(Map.get(opts, :params)) do
      meta = %{
        module: module,
        type: type,
        params: params,
        description: opts[:description] || "Custom distribution: #{name}",
        support: opts[:support] || {:neg_infinity, :infinity},
        constraints: opts[:constraints] || []
      }

      runtime_dists = get_runtime_distributions()
      new_dists = Map.put(runtime_dists, name, meta)
      :persistent_term.put(@runtime_registry_key, new_dists)
      :ok
    end
  end

  @doc """
  Unregister a runtime-registered distribution.

  Note: Cannot unregister built-in distributions.

  ## Examples

      iex> Registry.unregister(:custom)
      :ok
  """
  @spec unregister(distribution_name()) :: :ok | {:error, :builtin_distribution}
  def unregister(name) do
    if Map.has_key?(@distributions, name) do
      {:error, :builtin_distribution}
    else
      runtime_dists = get_runtime_distributions()
      new_dists = Map.delete(runtime_dists, name)
      :persistent_term.put(@runtime_registry_key, new_dists)
      :ok
    end
  end

  # ============================================================================
  # Public API - Statistics
  # ============================================================================

  @doc """
  Get registry statistics.

  ## Examples

      iex> stats = Registry.stats()
      iex> stats.total >= 25
      true
  """
  @spec stats() :: map()
  def stats do
    dists = all_distributions()

    %{
      total: map_size(dists),
      continuous: length(list_by_type(:continuous)),
      discrete: length(list_by_type(:discrete)),
      multivariate: length(list_by_type(:multivariate)),
      circular: length(list_by_type(:circular)),
      builtin: map_size(@distributions),
      runtime: map_size(get_runtime_distributions())
    }
  end

  @doc """
  Export registry to a serializable format.

  ## Examples

      iex> export = Registry.export()
      iex> is_map(Map.get(export, :distributions))
      true
  """
  @spec export() :: map()
  def export do
    %{
      version: "1.0.0",
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      distributions:
        all_distributions()
        |> Enum.map(fn {name, meta} ->
          {name,
           %{
             module: inspect(meta.module),
             type: meta.type,
             params: meta.params,
             description: meta.description,
             support: format_support(meta.support),
             constraints: format_constraints(meta.constraints)
           }}
        end)
        |> Enum.into(%{}),
      stats: stats()
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp all_distributions do
    Map.merge(@distributions, get_runtime_distributions())
  end

  defp get_runtime_distributions do
    case :persistent_term.get(@runtime_registry_key, nil) do
      nil -> %{}
      dists -> dists
    end
  end

  defp validate_type(nil), do: {:error, :type_required}

  defp validate_type(type) when type in [:continuous, :discrete, :multivariate, :circular],
    do: {:ok, type}

  defp validate_type(_), do: {:error, :invalid_type}

  defp validate_params_list(nil), do: {:error, :params_required}

  defp validate_params_list(params) when is_list(params) do
    if Enum.all?(params, &is_atom/1) do
      {:ok, params}
    else
      {:error, :params_must_be_atoms}
    end
  end

  defp validate_params_list(_), do: {:error, :params_must_be_list}

  defp format_support({a, b}) do
    "#{format_bound(a)} to #{format_bound(b)}"
  end

  defp format_support(other), do: inspect(other)

  defp format_bound(:neg_infinity), do: "-infinity"
  defp format_bound(:infinity), do: "infinity"
  defp format_bound(:param), do: "parameter-defined"
  defp format_bound(n) when is_number(n), do: to_string(n)
  defp format_bound(other), do: inspect(other)

  defp format_constraints(constraints) do
    Enum.map(constraints, fn {param, constraint} ->
      "#{param}: #{format_constraint(constraint)}"
    end)
    |> Enum.join(", ")
  end

  defp format_constraint(:any), do: "any value"
  defp format_constraint({:gt, 0}), do: "> 0"
  defp format_constraint({:gt, v}), do: "> #{v}"
  defp format_constraint({:gte, v}), do: ">= #{v}"
  defp format_constraint({:in, a, b}), do: "in [#{a}, #{b}]"
  defp format_constraint({:between, a, b}), do: "between #{a} and #{b}"
  defp format_constraint({:integer, inner}), do: "integer, #{format_constraint(inner)}"
  defp format_constraint(:probability_vector), do: "probability vector (sums to 1)"
  defp format_constraint(:positive_vector), do: "all positive values"
  defp format_constraint(other), do: inspect(other)
end
