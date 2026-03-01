defmodule Prismatic.Glossary.Term do
  @moduledoc """
  Behaviour and macro system for self-registering glossary terms.

  This module provides the foundation for a metaprogramming-driven glossary
  architecture where each term module automatically registers itself with rich
  metadata for UI rendering, search indexing, and cross-referencing.

  ## Usage

      defmodule Prismatic.Glossary.Terms.GenServer do
        use Prismatic.Glossary.Term

        register_term(%{
          slug: "genserver",
          title: "GenServer",
          description: "A generic server process behaviour in OTP",
          category: "elixir",
          domain: "beam",
          complexity: "intermediate",
          tags: ["otp", "elixir", "concurrency"],
          related_terms: ["supervisor", "agent", "task"],
          beam_related: true,
          security_relevant: false
        })
      end

  ## Dynamic Registration

  Most glossary terms (890+) are loaded dynamically from markdown files
  via `Prismatic.Glossary.TermLoader`. This behaviour enables optional
  Elixir-module-based terms that can provide custom rendering or
  computed metadata.

  ## Automatic Registration

  Terms are automatically registered in ETS during compilation via
  `@after_compile` hooks, providing sub-millisecond access to all term
  metadata without database queries.
  """

  @type term_config :: %{
          slug: String.t(),
          title: String.t(),
          description: String.t(),
          category: String.t(),
          domain: String.t(),
          complexity: String.t(),
          tags: [String.t()],
          related_terms: [String.t()],
          beam_related: boolean(),
          security_relevant: boolean(),
          content: String.t() | nil,
          weight: non_neg_integer(),
          stability: String.t()
        }

  @doc "Returns the term configuration map."
  @callback get_term_config() :: term_config()

  @doc "Returns custom rendered content for the term (optional override)."
  @callback render_content(opts :: keyword()) :: {:ok, String.t()} | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic.Glossary.Term

      import Prismatic.Glossary.Term, only: [register_term: 1]

      @doc false
      @impl true
      def render_content(_opts) do
        config = get_term_config()
        {:ok, Map.get(config, :content, "")}
      end

      defoverridable render_content: 1
    end
  end

  @doc """
  Macro for registering a glossary term in the global registry.

  Stores term configuration as a module attribute and sets up
  compile-time registration via `@after_compile`.
  """
  defmacro register_term(config) do
    quote do
      @term_config unquote(config)

      Prismatic.Glossary.Term.__validate_config__!(@term_config)

      @impl Prismatic.Glossary.Term
      def get_term_config, do: @term_config

      @after_compile Prismatic.Glossary.Term
    end
  end

  @doc """
  After-compile hook to register terms in ETS via TermRegistry.
  """
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :term_config) do
          [config] when is_map(config) ->
            Prismatic.Glossary.TermRegistry.register_term(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @valid_categories [
    "general",
    "elixir",
    "security",
    "ai",
    "data",
    "networking",
    "cryptography",
    "compliance",
    "osint",
    "beam",
    "web",
    "database",
    "devops",
    "architecture",
    "testing",
    "performance"
  ]

  @doc """
  Compile-time validation for term configuration.

  Raises `ArgumentError` if the config is invalid.
  """
  @spec __validate_config__!(map()) :: :ok
  def __validate_config__!(config) do
    unless Map.has_key?(config, :slug) do
      raise ArgumentError, "Term configuration must include :slug"
    end

    unless is_binary(config.slug) do
      raise ArgumentError, "Term slug must be a string, got: #{inspect(config.slug)}"
    end

    unless Map.has_key?(config, :title) do
      raise ArgumentError, "Term configuration must include :title"
    end

    unless is_binary(config.title) do
      raise ArgumentError, "Term title must be a string, got: #{inspect(config.title)}"
    end

    if Map.has_key?(config, :tags) do
      unless is_list(config.tags) do
        raise ArgumentError, "Term tags must be a list"
      end
    end

    if Map.has_key?(config, :related_terms) do
      unless is_list(config.related_terms) do
        raise ArgumentError, "Term related_terms must be a list"
      end
    end

    :ok
  end

  @doc """
  Validates term configuration (runtime, non-raising).
  """
  @spec validate_config(map()) :: :ok | {:error, term()}
  def validate_config(%{slug: slug, title: title} = _config)
      when is_binary(slug) and is_binary(title) do
    :ok
  end

  def validate_config(%{"slug" => slug, "title" => title} = _config)
      when is_binary(slug) and is_binary(title) do
    :ok
  end

  def validate_config(_config) do
    {:error, :invalid_config}
  end

  @doc """
  Returns the list of valid categories.
  """
  @spec valid_categories() :: [String.t()]
  def valid_categories, do: @valid_categories

  @doc """
  Helper to determine if a term matches search criteria.
  """
  @spec matches_search?(map(), String.t()) :: boolean()
  def matches_search?(term_config, query) when is_binary(query) and query != "" do
    searchable_text =
      [
        term_config[:title] || term_config["title"] || "",
        term_config[:description] || term_config["description"] || "",
        term_config[:category] || term_config["category"] || "",
        Enum.join(term_config[:tags] || term_config["tags"] || [], " ")
      ]
      |> Enum.join(" ")
      |> String.downcase()

    query_lower = String.downcase(query)
    String.contains?(searchable_text, query_lower)
  end

  def matches_search?(_term_config, _query), do: true

  @doc """
  Helper to determine if a term matches filter criteria.
  """
  @spec matches_filters?(map(), keyword()) :: boolean()
  def matches_filters?(term_config, filters) do
    Enum.all?(filters, fn
      {:category, "all"} ->
        true

      {:category, category} ->
        get_field(term_config, :category, "general") == category

      {:domain, domain} ->
        get_field(term_config, :domain, "general") == domain

      {:complexity, complexity} ->
        get_field(term_config, :complexity, "intermediate") == complexity

      {:beam_related, val} ->
        get_field(term_config, :beam_related, false) == val

      {:security_relevant, val} ->
        get_field(term_config, :security_relevant, false) == val

      {:tag, tag} ->
        tag in (get_field(term_config, :tags, []) || [])

      {_key, _value} ->
        true
    end)
  end

  defp get_field(config, key, default) when is_atom(key) do
    Map.get(config, key) || Map.get(config, Atom.to_string(key)) || default
  end
end
