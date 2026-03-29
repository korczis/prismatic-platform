defmodule PrismaticWeb.Contexts.PromptCollections do
  @moduledoc """
  Business logic context for Prompt Collection management in the Prompt Hub system.

  This context handles hierarchical organization of prompts, collection CRUD operations,
  prompt membership management, and access control. It provides a tree-like structure
  for organizing prompts into logical groups.

  ## Features

  - Collection CRUD operations
  - Hierarchical organization with parent-child relationships
  - Prompt membership management
  - Access control and visibility settings
  - Tree traversal and navigation
  - Bulk operations on collections and their prompts

  ## Usage

      # Create a collection
      {:ok, collection} = PromptCollections.create_collection(%{
        name: "Customer Service",
        description: "Prompts for customer support"
      }, "user123")

      # Add prompts to collection
      {:ok, _} = PromptCollections.add_prompt_to_collection(collection, prompt)

      # Get collection tree
      tree = PromptCollections.get_collection_tree(root_collection_id)

  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptCollection

  @type collection_filters :: %{
          optional(:name) => String.t(),
          optional(:visibility) => atom(),
          optional(:created_by) => String.t(),
          optional(:parent_id) => String.t() | nil,
          optional(:tags) => [String.t()]
        }

  @type tree_node :: %{
          collection: PromptCollection.t(),
          children: [tree_node()],
          prompt_count: integer()
        }

  @doc """
  Creates a new prompt collection.

  ## Examples

      iex> PromptCollections.create_collection(%{
      ...>   name: "AI Agents",
      ...>   description: "Collection for AI agent prompts"
      ...> }, "user123")
      {:ok, %PromptCollection{name: "AI Agents", slug: "ai-agents"}}

      iex> PromptCollections.create_collection(%{name: ""}, "user123")
      {:error, %Ecto.Changeset{}}

  """
  @spec create_collection(map(), String.t() | nil) :: {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  def create_collection(attrs, created_by \\ nil) do
    attrs_with_user = Map.put(attrs, :created_by, created_by)

    # Generate slug if not provided
    attrs_with_slug =
      case Map.get(attrs_with_user, :slug) do
        nil -> Map.put(attrs_with_user, :slug, PromptCollection.generate_slug(Map.get(attrs_with_user, :name)))
        slug -> Map.put(attrs_with_user, :slug, slug)
      end

    %PromptCollection{}
    |> PromptCollection.changeset(attrs_with_slug)
    |> Repo.insert()
  end

  @doc """
  Gets a collection by ID with optional preloading.

  ## Examples

      iex> PromptCollections.get_collection("collection-id")
      %PromptCollection{}

      iex> PromptCollections.get_collection("collection-id", [:prompts, :children])
      %PromptCollection{prompts: [...], children: [...]}

      iex> PromptCollections.get_collection("nonexistent")
      nil

  """
  @spec get_collection(String.t(), [atom()]) :: PromptCollection.t() | nil
  def get_collection(id, preload \\ []) do
    PromptCollection
    |> preload(^preload)
    |> Repo.get(id)
  end

  @doc """
  Gets a collection by slug with optional preloading.

  ## Examples

      iex> PromptCollections.get_collection_by_slug("ai-agents")
      %PromptCollection{}

      iex> PromptCollections.get_collection_by_slug("nonexistent")
      nil

  """
  @spec get_collection_by_slug(String.t(), [atom()]) :: PromptCollection.t() | nil
  def get_collection_by_slug(slug, preload \\ []) do
    PromptCollection
    |> where([c], c.slug == ^slug)
    |> preload(^preload)
    |> Repo.one()
  end

  @doc """
  Updates an existing collection.

  ## Examples

      iex> PromptCollections.update_collection(collection, %{name: "New Name"}, "user123")
      {:ok, %PromptCollection{}}

      iex> PromptCollections.update_collection(collection, %{name: ""}, "user123")
      {:error, %Ecto.Changeset{}}

  """
  @spec update_collection(PromptCollection.t(), map(), String.t() | nil) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec update_collection(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_collection(%PromptCollection{} = collection, attrs, updated_by \\ nil) do
    attrs_with_user = Map.put(attrs, :updated_by, updated_by)

    collection
    |> PromptCollection.update_changeset(attrs_with_user)
    |> Repo.update()
  end

  @doc """
  Deletes a collection and optionally its children.

  ## Examples

      iex> PromptCollections.delete_collection(collection)
      {:ok, %PromptCollection{}}

      iex> PromptCollections.delete_collection(collection, cascade: true)
      {:ok, %PromptCollection{}}  # Also deletes children

  """
  @spec delete_collection(PromptCollection.t(), keyword()) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec delete_collection(term(), term()) :: :ok | {:error, term()}
  def delete_collection(%PromptCollection{} = collection, opts \\ []) do
    cascade = Keyword.get(opts, :cascade, false)

    if cascade do
      delete_collection_cascade(collection)
    else
      Repo.delete(collection)
    end
  end

  @doc """
  Lists collections with filtering, sorting, and pagination.

  ## Examples

      iex> PromptCollections.list_collections()
      [%PromptCollection{}, ...]

      iex> PromptCollections.list_collections(%{visibility: :public}, %{page: 2})
      [%PromptCollection{}, ...]

  """
  @spec list_collections(collection_filters(), map()) :: [PromptCollection.t()]
  def list_collections(filters \\ %{}, opts \\ %{}) do
    PromptCollection
    |> apply_collection_filters(filters)
    |> apply_collection_sorting(opts)
    |> apply_collection_pagination(opts)
    |> Repo.all()
  end

  @doc """
  Gets root collections (collections without a parent).

  ## Examples

      iex> PromptCollections.get_root_collections()
      [%PromptCollection{parent_id: nil}, ...]

      iex> PromptCollections.get_root_collections(%{visibility: :public})
      [%PromptCollection{}, ...]

  """
  @spec get_root_collections(collection_filters()) :: [PromptCollection.t()]
  def get_root_collections(filters \\ %{}) do
    filters_with_root = Map.put(filters, :parent_id, nil)
    list_collections(filters_with_root, %{sort_by: :sort_order, sort_order: :asc})
  end

  @doc """
  Gets children of a collection.

  ## Examples

      iex> PromptCollections.get_children("parent-id")
      [%PromptCollection{}, ...]

      iex> PromptCollections.get_children("parent-id", %{visibility: :public})
      [%PromptCollection{}, ...]

  """
  @spec get_children(String.t(), collection_filters()) :: [PromptCollection.t()]
  def get_children(parent_id, filters \\ %{}) do
    filters_with_parent = Map.put(filters, :parent_id, parent_id)
    list_collections(filters_with_parent, %{sort_by: :sort_order, sort_order: :asc})
  end

  @doc """
  Gets the complete tree structure starting from a collection.

  Returns a nested structure with collections and their children,
  including prompt counts for each collection.

  ## Examples

      iex> PromptCollections.get_collection_tree("root-id")
      %{
        collection: %PromptCollection{},
        children: [
          %{collection: %PromptCollection{}, children: [], prompt_count: 5}
        ],
        prompt_count: 12
      }

  """
  @spec get_collection_tree(String.t() | nil, collection_filters()) :: tree_node() | nil
  def get_collection_tree(collection_id \\ nil, filters \\ %{}) do
    case collection_id do
      nil ->
        # Get all root collections
        roots = get_root_collections(filters)
        build_forest(roots, filters)

      id ->
        case get_collection(id) do
          nil -> nil
          collection -> build_tree_node(collection, filters)
        end
    end
  end

  @doc """
  Moves a collection to a different parent.

  ## Examples

      iex> PromptCollections.move_collection(collection, "new-parent-id", 1)
      {:ok, %PromptCollection{parent_id: "new-parent-id", sort_order: 1}}

      iex> PromptCollections.move_collection(collection, collection.id, 0)
      {:error, %Ecto.Changeset{}}  # Cannot be its own parent

  """
  @spec move_collection(PromptCollection.t(), String.t() | nil, integer()) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec move_collection(term(), term(), term()) :: term()
  def move_collection(%PromptCollection{} = collection, new_parent_id, new_sort_order \\ 0) do
    collection
    |> PromptCollection.move_changeset(new_parent_id, new_sort_order)
    |> Repo.update()
  end

  @doc """
  Adds a prompt to a collection.

  ## Examples

      iex> PromptCollections.add_prompt_to_collection(collection, prompt)
      {:ok, %PromptCollection{}}

      iex> PromptCollections.add_prompt_to_collection(collection, already_added_prompt)
      {:ok, %PromptCollection{}}  # Idempotent operation

  """
  @spec add_prompt_to_collection(PromptCollection.t(), Prompt.t()) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec add_prompt_to_collection(term(), term()) :: term()
  def add_prompt_to_collection(%PromptCollection{} = collection, %Prompt{} = prompt) do
    collection = Repo.preload(collection, :prompts)

    # Check if prompt is already in collection
    if prompt in collection.prompts do
      {:ok, collection}
    else
      collection
      |> Ecto.Changeset.change()
      |> Ecto.Changeset.put_assoc(:prompts, [prompt | collection.prompts])
      |> Repo.update()
    end
  end

  @doc """
  Removes a prompt from a collection.

  ## Examples

      iex> PromptCollections.remove_prompt_from_collection(collection, prompt)
      {:ok, %PromptCollection{}}

      iex> PromptCollections.remove_prompt_from_collection(collection, not_in_collection_prompt)
      {:ok, %PromptCollection{}}  # Idempotent operation

  """
  @spec remove_prompt_from_collection(PromptCollection.t(), Prompt.t()) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec remove_prompt_from_collection(term(), term()) :: term()
  def remove_prompt_from_collection(%PromptCollection{} = collection, %Prompt{} = prompt) do
    collection = Repo.preload(collection, :prompts)

    updated_prompts = Enum.reject(collection.prompts, &(&1.id == prompt.id))

    collection
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.put_assoc(:prompts, updated_prompts)
    |> Repo.update()
  end

  @doc """
  Gets all prompts in a collection and optionally its descendants.

  ## Examples

      iex> PromptCollections.get_collection_prompts("collection-id")
      [%Prompt{}, ...]

      iex> PromptCollections.get_collection_prompts("collection-id", recursive: true)
      [%Prompt{}, ...]  # Includes prompts from child collections

  """
  @spec get_collection_prompts(String.t(), keyword()) :: [Prompt.t()]
  def get_collection_prompts(collection_id, opts \\ []) do
    recursive = Keyword.get(opts, :recursive, false)

    if recursive do
      get_collection_prompts_recursive(collection_id)
    else
      case get_collection(collection_id, [:prompts]) do
        nil -> []
        collection -> collection.prompts
      end
    end
  end

  @doc """
  Counts prompts in a collection and optionally its descendants.

  ## Examples

      iex> PromptCollections.count_collection_prompts("collection-id")
      15

      iex> PromptCollections.count_collection_prompts("collection-id", recursive: true)
      42  # Includes prompts from child collections

  """
  @spec count_collection_prompts(String.t(), keyword()) :: integer()
  def count_collection_prompts(collection_id, opts \\ []) do
    recursive = Keyword.get(opts, :recursive, false)

    if recursive do
      count_collection_prompts_recursive(collection_id)
    else
      Repo.one(from(p in Prompt, join: c in assoc(p, :collections), where: c.id == ^collection_id, select: count(p.id)))
    end
  end

  @doc """
  Gets the full path of a collection including all parent names.

  ## Examples

      iex> PromptCollections.get_collection_path("collection-id")
      "Root / AI Agents / Customer Service"

      iex> PromptCollections.get_collection_path("root-collection-id")
      "Root Collection"

  """
  @spec get_collection_path(String.t()) :: String.t() | nil
  def get_collection_path(collection_id) do
    case get_collection(collection_id, [:parent]) do
      nil -> nil
      collection -> PromptCollection.get_full_path(collection)
    end
  end

  @doc """
  Searches collections by name, description, or tags.

  ## Examples

      iex> PromptCollections.search_collections("customer")
      [%PromptCollection{name: "Customer Service"}, ...]

      iex> PromptCollections.search_collections("ai", %{visibility: :public})
      [%PromptCollection{}, ...]

  """
  @spec search_collections(String.t(), collection_filters()) :: [PromptCollection.t()]
  def search_collections(search_term, filters \\ %{}) when is_binary(search_term) do
    search_pattern = "%#{search_term}%"

    PromptCollection
    |> where(
      [c],
      ilike(c.name, ^search_pattern) or
        ilike(c.description, ^search_pattern) or
        fragment("? && ARRAY[?]::text[]", c.tags, ^search_term)
    )
    |> apply_collection_filters(filters)
    |> order_by([c], asc: c.name)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets collection statistics including prompt counts and hierarchy depth.

  ## Examples

      iex> PromptCollections.get_collection_stats("collection-id")
      %{
        total_prompts: 25,
        direct_prompts: 15,
        child_collections: 3,
        max_depth: 2,
        total_descendants: 8
      }

  """
  @spec get_collection_stats(String.t()) :: map()
  def get_collection_stats(collection_id) do
    collection = get_collection(collection_id, [:prompts, :children])

    case collection do
      nil ->
        %{
          total_prompts: 0,
          direct_prompts: 0,
          child_collections: 0,
          max_depth: 0,
          total_descendants: 0
        }

      collection ->
        direct_prompts = length(collection.prompts)
        total_prompts = count_collection_prompts(collection_id, recursive: true)
        child_collections = length(collection.children)
        total_descendants = count_descendants(collection_id)
        max_depth = calculate_max_depth(collection_id)

        %{
          total_prompts: total_prompts,
          direct_prompts: direct_prompts,
          child_collections: child_collections,
          max_depth: max_depth,
          total_descendants: total_descendants
        }
    end
  end

  @doc """
  Bulk adds multiple prompts to a collection.

  ## Examples

      iex> PromptCollections.bulk_add_prompts(collection, [prompt1, prompt2, prompt3])
      {:ok, %PromptCollection{}}

  """
  @spec bulk_add_prompts(PromptCollection.t(), [Prompt.t()]) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec bulk_add_prompts(term(), term()) :: term()
  def bulk_add_prompts(%PromptCollection{} = collection, prompts) when is_list(prompts) do
    collection = Repo.preload(collection, :prompts)

    # Get unique prompts not already in collection
    existing_ids = MapSet.new(collection.prompts, & &1.id)
    new_prompts = Enum.reject(prompts, &MapSet.member?(existing_ids, &1.id))

    updated_prompts = collection.prompts ++ new_prompts

    collection
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.put_assoc(:prompts, updated_prompts)
    |> Repo.update()
  end

  @doc """
  Bulk removes multiple prompts from a collection.

  ## Examples

      iex> PromptCollections.bulk_remove_prompts(collection, [prompt1, prompt2])
      {:ok, %PromptCollection{}}

  """
  @spec bulk_remove_prompts(PromptCollection.t(), [Prompt.t()]) ::
          {:ok, PromptCollection.t()} | {:error, Ecto.Changeset.t()}
  @spec bulk_remove_prompts(term(), term()) :: term()
  def bulk_remove_prompts(%PromptCollection{} = collection, prompts) when is_list(prompts) do
    collection = Repo.preload(collection, :prompts)

    remove_ids = MapSet.new(prompts, & &1.id)
    updated_prompts = Enum.reject(collection.prompts, &MapSet.member?(remove_ids, &1.id))

    collection
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.put_assoc(:prompts, updated_prompts)
    |> Repo.update()
  end

  # Private helper functions

  defp delete_collection_cascade(collection) do
    Repo.transaction(fn ->
      # Delete all child collections recursively
      children = get_children(collection.id)
      Enum.each(children, &delete_collection_cascade/1)

      # Delete the collection itself
      case Repo.delete(collection) do
        {:ok, deleted} -> deleted
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  defp apply_collection_filters(query, filters) do
    Enum.reduce(filters, query, fn {key, value}, acc ->
      apply_collection_filter(acc, key, value)
    end)
  end

  defp apply_collection_filter(query, :name, name) when is_binary(name) do
    from(c in query, where: ilike(c.name, ^"%#{name}%"))
  end

  defp apply_collection_filter(query, :visibility, visibility) when is_atom(visibility) do
    from(c in query, where: c.visibility == ^visibility)
  end

  defp apply_collection_filter(query, :created_by, created_by) when is_binary(created_by) do
    from(c in query, where: c.created_by == ^created_by)
  end

  defp apply_collection_filter(query, :parent_id, parent_id) do
    case parent_id do
      nil -> from(c in query, where: is_nil(c.parent_id))
      id when is_binary(id) -> from(c in query, where: c.parent_id == ^id)
    end
  end

  defp apply_collection_filter(query, :tags, tags) when is_list(tags) and tags != [] do
    from(c in query, where: fragment("? && ?", c.tags, ^tags))
  end

  defp apply_collection_filter(query, _key, _value), do: query

  defp apply_collection_sorting(query, opts) do
    sort_by = Map.get(opts, :sort_by, :name)
    sort_order = Map.get(opts, :sort_order, :asc)

    case sort_order do
      :asc -> from(c in query, order_by: [asc: field(c, ^sort_by)])
      :desc -> from(c in query, order_by: [desc: field(c, ^sort_by)])
    end
  end

  defp apply_collection_pagination(query, opts) do
    page = Map.get(opts, :page, 1)
    page_size = Map.get(opts, :page_size, 20)
    offset = (page - 1) * page_size

    from(c in query, limit: ^page_size, offset: ^offset)
  end

  defp build_forest(root_collections, filters) do
    Enum.map(root_collections, &build_tree_node(&1, filters))
  end

  defp build_tree_node(collection, filters) do
    children = get_children(collection.id, filters)
    child_nodes = Enum.map(children, &build_tree_node(&1, filters))
    prompt_count = count_collection_prompts(collection.id)

    %{
      collection: collection,
      children: child_nodes,
      prompt_count: prompt_count
    }
  end

  defp get_collection_prompts_recursive(collection_id) do
    # Get all descendant collection IDs
    descendant_ids = get_descendant_ids(collection_id)
    all_collection_ids = [collection_id | descendant_ids]

    Repo.all(
      from(p in Prompt,
        join: c in assoc(p, :collections),
        where: c.id in ^all_collection_ids,
        distinct: p.id,
        limit: 1000
      )
    )
  end

  defp count_collection_prompts_recursive(collection_id) do
    # Get all descendant collection IDs
    descendant_ids = get_descendant_ids(collection_id)
    all_collection_ids = [collection_id | descendant_ids]

    Repo.one(
      from(p in Prompt,
        join: c in assoc(p, :collections),
        where: c.id in ^all_collection_ids,
        select: count(p.id, :distinct)
      )
    )
  end

  defp get_descendant_ids(collection_id) do
    children = get_children(collection_id)

    Enum.flat_map(children, fn child ->
      [child.id | get_descendant_ids(child.id)]
    end)
  end

  defp count_descendants(collection_id) do
    length(get_descendant_ids(collection_id))
  end

  defp calculate_max_depth(collection_id, current_depth \\ 0) do
    children = get_children(collection_id)

    case children do
      [] ->
        current_depth

      children ->
        child_depths = Enum.map(children, &calculate_max_depth(&1.id, current_depth + 1))
        Enum.max(child_depths)
    end
  end
end
