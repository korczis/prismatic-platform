defmodule Prismatic.Social.Search do
  @moduledoc """
  Search helper module for traits and modalities.

  Provides comprehensive search functionality including:
  - Full-text search across name, category/dimension, description
  - Fuzzy matching for typo tolerance
  - Category/dimension filtering
  - Use case filtering
  - Result ranking and sorting
  - Pagination support

  ## Examples

      # Search traits
      iex> Search.search_traits("leadership")
      {:ok, [%Trait{name: "Leadership Orientation", ...}, ...]}

      # Search with filters
      iex> Search.search_traits("comm", category: "social_dynamics")
      {:ok, [%Trait{category: "social_dynamics", ...}]}

      # Search modalities
      iex> Search.search_modalities("translate", dimension: "communicative")
      {:ok, [%Modality{dimension: "communicative", ...}]}

      # Fuzzy search
      iex> Search.search_traits("leadrship", fuzzy: true)
      {:ok, [%Trait{name: "Leadership Orientation", ...}]}

      # Paginated results
      iex> Search.search_traits("social", limit: 10, offset: 0)
      {:ok, [%Trait{...}, ...]}

  """

  import Ecto.Query
  alias Prismatic.Repo
  alias Prismatic.Social.{Modality, Trait}

  @type search_opts :: [
          category: String.t(),
          dimension: String.t(),
          fuzzy: boolean(),
          limit: pos_integer(),
          offset: non_neg_integer(),
          sort_by: :relevance | :name | :category | :dimension,
          order: :asc | :desc
        ]

  # =============================================================================
  # TRAIT SEARCH
  # =============================================================================

  @doc """
  Search traits by query string with optional filters.

  ## Options

  - `:category` - Filter by category (exact match)
  - `:fuzzy` - Enable fuzzy matching (default: false)
  - `:limit` - Maximum results (default: 50)
  - `:offset` - Pagination offset (default: 0)
  - `:sort_by` - Sort field: `:relevance`, `:name`, `:category` (default: `:relevance`)
  - `:order` - Sort order: `:asc`, `:desc` (default: `:desc` for relevance, `:asc` for others)

  ## Examples

      Search.search_traits("leadership")
      Search.search_traits("comm", category: "social_dynamics", limit: 10)
      Search.search_traits("leadrship", fuzzy: true)

  """
  @spec search_traits(String.t(), search_opts()) :: {:ok, [Trait.t()]} | {:error, term()}
  def search_traits(query, opts \\ []) when is_binary(query) do
    category = Keyword.get(opts, :category)
    fuzzy = Keyword.get(opts, :fuzzy, false)
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)
    sort_by = Keyword.get(opts, :sort_by, :relevance)
    order = Keyword.get(opts, :order, default_order(sort_by))

    try do
      results =
        Trait
        |> filter_by_category(category)
        |> search_query(query, fuzzy, :trait)
        |> sort_results(sort_by, order, :trait)
        |> limit(^limit)
        |> offset(^offset)
        |> Repo.all()

      {:ok, results}
    rescue
      e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
        {:error, e}
    end
  end

  @doc """
  Search traits by use case.

  Returns traits that include the specified use case in their `use_cases` array.

  ## Examples

      Search.search_traits_by_use_case("conflict resolution")
      Search.search_traits_by_use_case("team building", limit: 10)

  """
  @spec search_traits_by_use_case(String.t(), Keyword.t()) ::
          {:ok, [Trait.t()]} | {:error, term()}
  @spec search_traits_by_use_case(term(), term()) :: term()
  def search_traits_by_use_case(use_case, opts \\ []) when is_binary(use_case) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    try do
      # PostgreSQL array contains operator
      results =
        Trait
        |> where([t], fragment("? @> ARRAY[?]::text[]", t.use_cases, ^use_case))
        |> order_by([t], t.name)
        |> limit(^limit)
        |> offset(^offset)
        |> Repo.all()

      {:ok, results}
    rescue
      e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
        {:error, e}
    end
  end

  @doc """
  Get all traits for a specific category.

  ## Examples

      Search.get_traits_by_category("social_dynamics")
      Search.get_traits_by_category("cognitive_patterns", limit: 20)

  """
  @spec get_traits_by_category(String.t(), Keyword.t()) :: {:ok, [Trait.t()]} | {:error, term()}
  def get_traits_by_category(category, opts \\ []) when is_binary(category) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    try do
      results =
        Trait
        |> where([t], t.category == ^category)
        |> order_by([t], t.name)
        |> limit(^limit)
        |> offset(^offset)
        |> Repo.all()

      {:ok, results}
    rescue
      e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
        {:error, e}
    end
  end

  # =============================================================================
  # MODALITY SEARCH
  # =============================================================================

  @doc """
  Search modalities by query string with optional filters.

  ## Options

  - `:dimension` - Filter by dimension (exact match)
  - `:fuzzy` - Enable fuzzy matching (default: false)
  - `:limit` - Maximum results (default: 50)
  - `:offset` - Pagination offset (default: 0)
  - `:sort_by` - Sort field: `:relevance`, `:name`, `:dimension` (default: `:relevance`)
  - `:order` - Sort order: `:asc`, `:desc` (default: `:desc` for relevance, `:asc` for others)

  ## Examples

      Search.search_modalities("translate")
      Search.search_modalities("comm", dimension: "communicative", limit: 10)
      Search.search_modalities("translat", fuzzy: true)

  """
  @spec search_modalities(String.t(), search_opts()) :: {:ok, [Modality.t()]} | {:error, term()}
  def search_modalities(query, opts \\ []) when is_binary(query) do
    dimension = Keyword.get(opts, :dimension)
    fuzzy = Keyword.get(opts, :fuzzy, false)
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)
    sort_by = Keyword.get(opts, :sort_by, :relevance)
    order = Keyword.get(opts, :order, default_order(sort_by))

    try do
      results =
        Modality
        |> filter_by_dimension(dimension)
        |> search_query(query, fuzzy, :modality)
        |> sort_results(sort_by, order, :modality)
        |> limit(^limit)
        |> offset(^offset)
        |> Repo.all()

      {:ok, results}
    rescue
      e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
        {:error, e}
    end
  end

  @doc """
  Search modalities by use case.

  Returns modalities that include the specified use case in their `use_cases` array.

  ## Examples

      Search.search_modalities_by_use_case("conflict resolution")
      Search.search_modalities_by_use_case("team building", limit: 10)

  """
  @spec search_modalities_by_use_case(String.t(), Keyword.t()) ::
          {:ok, [Modality.t()]} | {:error, term()}
  @spec search_modalities_by_use_case(term(), term()) :: term()
  def search_modalities_by_use_case(use_case, opts \\ []) when is_binary(use_case) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    try do
      results =
        Modality
        |> where([m], fragment("? @> ARRAY[?]::text[]", m.use_cases, ^use_case))
        |> order_by([m], m.name)
        |> limit(^limit)
        |> offset(^offset)
        |> Repo.all()

      {:ok, results}
    rescue
      e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
        {:error, e}
    end
  end

  @doc """
  Get all modalities for a specific dimension.

  ## Examples

      Search.get_modalities_by_dimension("epistemic")
      Search.get_modalities_by_dimension("communicative", limit: 20)

  """
  @spec get_modalities_by_dimension(String.t(), Keyword.t()) ::
          {:ok, [Modality.t()]} | {:error, term()}
  @spec get_modalities_by_dimension(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_modalities_by_dimension(dimension, opts \\ []) when is_binary(dimension) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    try do
      results =
        Modality
        |> where([m], m.dimension == ^dimension)
        |> order_by([m], m.name)
        |> limit(^limit)
        |> offset(^offset)
        |> Repo.all()

      {:ok, results}
    rescue
      e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
        {:error, e}
    end
  end

  # =============================================================================
  # AGGREGATION & STATISTICS
  # =============================================================================

  @doc """
  Get trait statistics and counts.

  Returns counts by category and total count.

  ## Example

      iex> Search.trait_stats()
      {:ok, %{
        total: 270,
        by_category: %{
          "social_dynamics" => 45,
          "cognitive_patterns" => 38,
          ...
        }
      }}

  """
  @spec trait_stats() :: {:ok, map()} | {:error, term()}
  def trait_stats do
    total = Repo.aggregate(Trait, :count, :id)

    by_category =
      Trait
      |> group_by([t], t.category)
      |> select([t], {t.category, count(t.id)})
      |> Repo.all()
      |> Map.new()

    {:ok, %{total: total, by_category: by_category}}
  rescue
    e in [
      Ecto.QueryError,
      Ecto.Query.CastError,
      Ecto.NoResultsError,
      Ecto.MultipleResultsError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      {:error, e}
  end

  @doc """
  Get modality statistics and counts.

  Returns counts by dimension and total count.

  ## Example

      iex> Search.modality_stats()
      {:ok, %{
        total: 155,
        by_dimension: %{
          "epistemic" => 20,
          "communicative" => 20,
          ...
        }
      }}

  """
  @spec modality_stats() :: {:ok, map()} | {:error, term()}
  def modality_stats do
    total = Repo.aggregate(Modality, :count, :id)

    by_dimension =
      Modality
      |> group_by([m], m.dimension)
      |> select([m], {m.dimension, count(m.id)})
      |> Repo.all()
      |> Map.new()

    {:ok, %{total: total, by_dimension: by_dimension}}
  rescue
    e in [
      Ecto.QueryError,
      Ecto.Query.CastError,
      Ecto.NoResultsError,
      Ecto.MultipleResultsError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      {:error, e}
  end

  # =============================================================================
  # PRIVATE HELPERS
  # =============================================================================

  # Filter by category (traits)
  defp filter_by_category(query, nil), do: query

  defp filter_by_category(query, category) do
    where(query, [t], t.category == ^category)
  end

  # Filter by dimension (modalities)
  defp filter_by_dimension(query, nil), do: query

  defp filter_by_dimension(query, dimension) do
    where(query, [m], m.dimension == ^dimension)
  end

  # Build search query with fuzzy matching option
  defp search_query(query, search_term, fuzzy, type) do
    search_pattern = if fuzzy, do: fuzzy_pattern(search_term), else: "%#{search_term}%"

    case type do
      :trait ->
        query
        |> where(
          [t],
          ilike(t.name, ^search_pattern) or
            ilike(t.category, ^search_pattern) or
            ilike(t.description, ^search_pattern)
        )

      :modality ->
        query
        |> where(
          [m],
          ilike(m.name, ^search_pattern) or
            ilike(m.dimension, ^search_pattern) or
            ilike(m.description, ^search_pattern)
        )
    end
  end

  # Generate fuzzy search pattern (allows 1-2 character variations)
  defp fuzzy_pattern(term) do
    # Simple fuzzy: add % between characters for flexibility
    chars = String.graphemes(term)
    pattern = Enum.join(chars, "%")
    "%#{pattern}%"
  end

  # Sort results
  defp sort_results(query, :relevance, order, type) do
    # Relevance: prioritize name matches, then category/dimension, then description
    case type do
      :trait ->
        query
        |> order_by(
          [t],
          [
            {^order, fragment("CASE WHEN ? ILIKE ? THEN 1 ELSE 2 END", t.name, "%")},
            {^order, t.name}
          ]
        )

      :modality ->
        query
        |> order_by(
          [m],
          [
            {^order, fragment("CASE WHEN ? ILIKE ? THEN 1 ELSE 2 END", m.name, "%")},
            {^order, m.name}
          ]
        )
    end
  end

  defp sort_results(query, :name, order, _type) do
    order_by(query, [r], [{^order, r.name}])
  end

  defp sort_results(query, :category, order, :trait) do
    order_by(query, [t], [{^order, t.category}, {:asc, t.name}])
  end

  defp sort_results(query, :dimension, order, :modality) do
    order_by(query, [m], [{^order, m.dimension}, {:asc, m.name}])
  end

  defp sort_results(query, _sort_by, _order, _type), do: query

  # Default sort order
  defp default_order(:relevance), do: :desc
  defp default_order(_), do: :asc
end
