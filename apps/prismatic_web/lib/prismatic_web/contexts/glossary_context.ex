defmodule PrismaticWeb.Contexts.GlossaryContext do
  @moduledoc """
  Context module for glossary term operations.

  Provides CRUD operations for glossary terms with UI metadata.
  This is the existing API that Academy will compose (no new Learn APIs).

  ## Architecture Compliance

  - Standard Ecto context pattern
  - Foundation for Academy content composition
  - No Learn-specific logic (pure data operations)
  - Integration with existing platform storage
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.GlossaryTerm

  @doc """
  Returns the list of glossary terms.

  ## Examples

      iex> list_glossary_terms()
      [%GlossaryTerm{}, ...]

      iex> list_glossary_terms(domain: "risk_analysis")
      [%GlossaryTerm{domain: "risk_analysis"}, ...]
  """
  @spec list_glossary_terms(keyword()) :: [GlossaryTerm.t()]
  def list_glossary_terms(opts \\ []) do
    query = from(g in GlossaryTerm, order_by: [asc: g.title])

    query
    |> maybe_filter_by_domain(opts[:domain])
    |> maybe_filter_by_complexity(opts[:complexity_level])
    |> maybe_filter_by_academy(opts[:has_academy])
    |> maybe_filter_by_labs(opts[:has_labs])
    |> Repo.all()
  end

  @doc """
  Gets a single glossary term by ID.

  Raises `Ecto.NoResultsError` if the term does not exist.

  ## Examples

      iex> get_glossary_term!(123)
      %GlossaryTerm{}

      iex> get_glossary_term!(456)
      ** (Ecto.NoResultsError)
  """
  @spec get_glossary_term!(binary()) :: GlossaryTerm.t()
  def get_glossary_term!(id), do: Repo.get!(GlossaryTerm, id)

  @doc """
  Gets a single glossary term by slug.

  ## Examples

      iex> get_glossary_term_by_slug("bifurcation")
      {:ok, %GlossaryTerm{}}

      iex> get_glossary_term_by_slug("nonexistent")
      {:error, :not_found}
  """
  @spec get_glossary_term_by_slug(String.t()) :: {:ok, GlossaryTerm.t()} | {:error, :not_found}
  def get_glossary_term_by_slug(slug) do
    case Repo.get_by(GlossaryTerm, slug: slug) do
      nil -> {:error, :not_found}
      term -> {:ok, term}
    end
  end

  @doc """
  Creates a glossary term.

  ## Examples

      iex> create_glossary_term(%{field: value})
      {:ok, %GlossaryTerm{}}

      iex> create_glossary_term(%{field: bad_value})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_glossary_term(map()) :: {:ok, GlossaryTerm.t()} | {:error, Ecto.Changeset.t()}
  def create_glossary_term(attrs \\ %{}) do
    %GlossaryTerm{}
    |> GlossaryTerm.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a glossary term.

  ## Examples

      iex> update_glossary_term(term, %{field: new_value})
      {:ok, %GlossaryTerm{}}

      iex> update_glossary_term(term, %{field: bad_value})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_glossary_term(GlossaryTerm.t(), map()) ::
          {:ok, GlossaryTerm.t()} | {:error, Ecto.Changeset.t()}
  def update_glossary_term(%GlossaryTerm{} = term, attrs) do
    term
    |> GlossaryTerm.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a glossary term.

  ## Examples

      iex> delete_glossary_term(term)
      {:ok, %GlossaryTerm{}}

      iex> delete_glossary_term(term)
      {:error, %Ecto.Changeset{}}
  """
  @spec delete_glossary_term(GlossaryTerm.t()) ::
          {:ok, GlossaryTerm.t()} | {:error, Ecto.Changeset.t()}
  def delete_glossary_term(%GlossaryTerm{} = term) do
    Repo.delete(term)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking term changes.

  ## Examples

      iex> change_glossary_term(term)
      %Ecto.Changeset{data: %GlossaryTerm{}}
  """
  @spec change_glossary_term(GlossaryTerm.t(), map()) :: Ecto.Changeset.t()
  def change_glossary_term(%GlossaryTerm{} = term, attrs \\ %{}) do
    GlossaryTerm.changeset(term, attrs)
  end

  @doc """
  Search glossary terms by text.

  ## Examples

      iex> search_glossary_terms("risk")
      [%GlossaryTerm{title: "Risk Scoring"}, ...]
  """
  @spec search_glossary_terms(String.t()) :: [GlossaryTerm.t()]
  def search_glossary_terms(search_text) when is_binary(search_text) and search_text != "" do
    search_pattern = "%#{String.downcase(search_text)}%"

    from(g in GlossaryTerm,
      where:
        ilike(g.title, ^search_pattern) or
          ilike(g.definition, ^search_pattern) or
          ilike(g.slug, ^search_pattern) or
          fragment("? && ?", g.tags, [^String.downcase(search_text)]),
      order_by: [
        desc: fragment("similarity(?, ?)", g.title, ^search_text),
        asc: g.title
      ]
    )
    |> Repo.all()
  end

  def search_glossary_terms(_), do: []

  @doc """
  Get related terms for a given term.

  ## Examples

      iex> get_related_terms("bifurcation")
      [%GlossaryTerm{}, ...]
  """
  @spec get_related_terms(String.t()) :: [GlossaryTerm.t()]
  def get_related_terms(slug) do
    case get_glossary_term_by_slug(slug) do
      {:ok, %GlossaryTerm{related_terms: related_slugs}} when is_list(related_slugs) ->
        from(g in GlossaryTerm,
          where: g.slug in ^related_slugs,
          order_by: [asc: g.title]
        )
        |> Repo.all()

      _ ->
        []
    end
  end

  @doc """
  Get terms by domain.

  ## Examples

      iex> get_terms_by_domain("risk_analysis")
      [%GlossaryTerm{}, ...]
  """
  @spec get_terms_by_domain(String.t()) :: [GlossaryTerm.t()]
  def get_terms_by_domain(domain) when is_binary(domain) do
    from(g in GlossaryTerm,
      where: g.domain == ^domain,
      order_by: [asc: g.complexity_level, asc: g.title]
    )
    |> Repo.all()
  end

  @doc """
  Get terms with Academy content.

  ## Examples

      iex> get_terms_with_academy()
      [%GlossaryTerm{}, ...]
  """
  @spec get_terms_with_academy() :: [GlossaryTerm.t()]
  def get_terms_with_academy do
    from(g in GlossaryTerm,
      where: fragment("?->>'has_academy' = 'true'", g.ui_config),
      order_by: [asc: g.title]
    )
    |> Repo.all()
  end

  @doc """
  Get terms with Labs integration.

  ## Examples

      iex> get_terms_with_labs()
      [%GlossaryTerm{}, ...]
  """
  @spec get_terms_with_labs() :: [GlossaryTerm.t()]
  def get_terms_with_labs do
    from(g in GlossaryTerm,
      where: fragment("?->>'has_labs' = 'true'", g.ui_config),
      order_by: [asc: g.title]
    )
    |> Repo.all()
  end

  @doc """
  Seed the database with initial glossary terms.

  ## Examples

      iex> seed_glossary_terms()
      :ok
  """
  @spec seed_glossary_terms() :: :ok
  def seed_glossary_terms do
    terms = GlossaryTerm.seed_data()

    Enum.each(terms, fn term_attrs ->
      case get_glossary_term_by_slug(term_attrs.slug) do
        {:error, :not_found} ->
          create_glossary_term(term_attrs)

        {:ok, existing_term} ->
          update_glossary_term(existing_term, term_attrs)
      end
    end)

    :ok
  end

  # Private filter functions

  defp maybe_filter_by_domain(query, nil), do: query
  defp maybe_filter_by_domain(query, domain), do: where(query, [g], g.domain == ^domain)

  defp maybe_filter_by_complexity(query, nil), do: query

  defp maybe_filter_by_complexity(query, level),
    do: where(query, [g], g.complexity_level == ^level)

  defp maybe_filter_by_academy(query, nil), do: query

  defp maybe_filter_by_academy(query, true),
    do: where(query, [g], fragment("?->>'has_academy' = 'true'", g.ui_config))

  defp maybe_filter_by_academy(query, false),
    do: where(query, [g], fragment("?->>'has_academy' != 'true'", g.ui_config))

  defp maybe_filter_by_labs(query, nil), do: query

  defp maybe_filter_by_labs(query, true),
    do: where(query, [g], fragment("?->>'has_labs' = 'true'", g.ui_config))

  defp maybe_filter_by_labs(query, false),
    do: where(query, [g], fragment("?->>'has_labs' != 'true'", g.ui_config))
end