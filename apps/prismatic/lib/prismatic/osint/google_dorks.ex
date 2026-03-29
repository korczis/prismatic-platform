defmodule Prismatic.OSINT.GoogleDorks do
  @moduledoc """
  Context module for managing Google Dorks.

  Provides CRUD operations and search functionality for Google Dorks.
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias Prismatic.OSINT.GoogleDork

  @doc """
  Returns the list of google_dorks with optional pagination.

  ## Examples

      iex> list_google_dorks()
      [%GoogleDork{}, ...]

      iex> list_google_dorks(page: 1, per_page: 20)
      {[%GoogleDork{}, ...], %{total: 100, page: 1, per_page: 20, total_pages: 5}}

  """
  @spec list_google_dorks(term()) :: list()
  def list_google_dorks(opts \\ []) do
    query = from g in GoogleDork, order_by: [desc: g.popularity_score, asc: g.name]

    # Apply filters if provided
    query = apply_filters(query, opts)

    # Check if pagination is requested
    case {Keyword.get(opts, :page), Keyword.get(opts, :per_page)} do
      {nil, nil} ->
        # Return simple list without pagination (bounded to prevent OOM)
        Repo.all(from q in query, limit: 5000)

      {page, per_page} ->
        # Return paginated results
        page = page || 1
        per_page = per_page || 20
        offset = (page - 1) * per_page

        total = Repo.aggregate(query, :count, :id)
        results = Repo.all(from q in query, limit: ^per_page, offset: ^offset)

        {results,
         %{
           total: total,
           page: page,
           per_page: per_page,
           total_pages: ceil(total / per_page)
         }}
    end
  end

  defp apply_filters(query, opts) do
    query
    |> filter_by_category(Keyword.get(opts, :category))
    |> filter_by_difficulty(Keyword.get(opts, :difficulty))
    |> filter_by_tag(Keyword.get(opts, :tag))
    |> filter_by_search(Keyword.get(opts, :search))
  end

  defp filter_by_category(query, nil), do: query

  defp filter_by_category(query, category) do
    from g in query, where: g.category == ^category
  end

  defp filter_by_difficulty(query, nil), do: query

  defp filter_by_difficulty(query, difficulty) do
    from g in query, where: g.difficulty == ^difficulty
  end

  defp filter_by_tag(query, nil), do: query

  defp filter_by_tag(query, tag) do
    from g in query, where: ^tag in g.tags
  end

  defp filter_by_search(query, nil), do: query

  defp filter_by_search(query, search_term) do
    search_pattern = "%#{search_term}%"

    from g in query,
      where:
        ilike(g.name, ^search_pattern) or
          ilike(g.description, ^search_pattern) or
          ilike(g.query_template, ^search_pattern)
  end

  @doc """
  Gets a single google_dork by ID.

  Raises `Ecto.NoResultsError` if the Google dork does not exist.

  ## Examples

      iex> get_google_dork!(123)
      %GoogleDork{}

      iex> get_google_dork!(456)
      ** (Ecto.NoResultsError)

  """
  @spec get_google_dork!(term()) :: GoogleDork.t()
  def get_google_dork!(id), do: Repo.get!(GoogleDork, id)

  @doc """
  Gets a single google_dork by slug.

  ## Examples

      iex> get_google_dork_by_slug("find-pdf-files")
      %GoogleDork{}

  """
  @spec get_google_dork_by_slug(term()) :: {:ok, term()} | {:error, term()}
  def get_google_dork_by_slug(slug) do
    from(g in GoogleDork, limit: 10_000)
    |> Repo.all()
    |> Enum.find(fn dork -> GoogleDork.slug_from_name(dork.name) == slug end)
  end

  @doc """
  Creates a google_dork.

  ## Examples

      iex> create_google_dork(%{field: value})
      {:ok, %GoogleDork{}}

      iex> create_google_dork(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_google_dork(term()) :: {:ok, term()} | {:error, term()}
  def create_google_dork(attrs \\ %{}) do
    %GoogleDork{}
    |> GoogleDork.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a google_dork.

  ## Examples

      iex> update_google_dork(google_dork, %{field: new_value})
      {:ok, %GoogleDork{}}

      iex> update_google_dork(google_dork, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_google_dork(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_google_dork(%GoogleDork{} = google_dork, attrs) do
    google_dork
    |> GoogleDork.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a google_dork.

  ## Examples

      iex> delete_google_dork(google_dork)
      {:ok, %GoogleDork{}}

      iex> delete_google_dork(google_dork)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_google_dork(term()) :: :ok | {:error, term()}
  def delete_google_dork(%GoogleDork{} = google_dork) do
    Repo.delete(google_dork)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking google_dork changes.

  ## Examples

      iex> change_google_dork(google_dork)
      %Ecto.Changeset{data: %GoogleDork{}}

  """
  @spec change_google_dork(term(), term()) :: term()
  def change_google_dork(%GoogleDork{} = google_dork, attrs \\ %{}) do
    GoogleDork.changeset(google_dork, attrs)
  end

  @doc """
  Returns all unique categories.

  ## Examples

      iex> list_categories()
      ["Files", "Vulnerabilities", "Login Pages", ...]

  """
  @spec list_categories() :: list()
  def list_categories do
    GoogleDork
    |> select([g], g.category)
    |> distinct(true)
    |> where([g], not is_nil(g.category))
    |> order_by([g], asc: g.category)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Returns all unique tags.

  ## Examples

      iex> list_tags()
      ["pdf", "security", "admin", ...]

  """
  @spec list_tags() :: list()
  def list_tags do
    GoogleDork
    |> select([g], fragment("unnest(?)", g.tags))
    |> distinct(true)
    |> limit(1000)
    |> Repo.all()
    |> Enum.sort()
  end

  @doc """
  Increments popularity score for a dork.

  ## Examples

      iex> increment_popularity(google_dork)
      {:ok, %GoogleDork{}}

  """
  @spec increment_popularity(term()) :: term()
  def increment_popularity(%GoogleDork{} = google_dork) do
    google_dork
    |> Ecto.Changeset.change(popularity_score: google_dork.popularity_score + 1)
    |> Repo.update()
  end

  @doc """
  Interpolates variables into a Google Dork query template.

  ## Examples

      iex> interpolate_query("site:{{domain}}", %{"domain" => "example.com"}, [%{"name" => "domain"}])
      "site:example.com"

  """
  @spec interpolate_query(String.t(), map(), list()) :: String.t()
  def interpolate_query(template, variables, variable_definitions \\ []) do
    # Process all variables in one pass to handle both regular and negated patterns
    Enum.reduce(variable_definitions, template, fn var_def, acc ->
      name = var_def["name"]
      value = Map.get(variables, name, var_def["default"] || "")

      # Replace both {{var}} and -{{var}} patterns
      # For negated patterns, add parentheses around the value
      acc
      |> String.replace("-{{#{name}}}", "-(#{value})")
      |> String.replace("{{#{name}}}", to_string(value))
    end)
  end

  @doc """
  Validates variables against their specifications.

  ## Examples

      iex> validate_variables([%{"name" => "domain", "required" => true}], %{"domain" => "example.com"})
      :ok

  """
  @spec validate_variables(list(), map()) :: :ok | {:error, String.t()}
  def validate_variables(variable_specs, variables) do
    Enum.reduce_while(variable_specs, :ok, fn var_spec, _acc ->
      name = var_spec["name"]
      value = Map.get(variables, name)

      cond do
        var_spec["required"] && is_nil(value) ->
          {:halt, {:error, "Required variable #{name} is missing"}}

        !is_nil(value) && Map.has_key?(var_spec, "validation") ->
          case Regex.match?(~r/#{var_spec["validation"]}/, to_string(value)) do
            true -> {:cont, :ok}
            false -> {:halt, {:error, "Invalid format for #{name}"}}
          end

        true ->
          {:cont, :ok}
      end
    end)
  end
end
