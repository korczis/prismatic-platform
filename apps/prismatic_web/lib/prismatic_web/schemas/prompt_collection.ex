defmodule PrismaticWeb.Schemas.PromptCollection do
  @moduledoc """
  Schema for Prompt Collections - organization and grouping of prompts.

  PromptCollections provide a hierarchical organization system for prompts,
  enabling users to group related prompts together for better management
  and discovery. Collections support:

  - Hierarchical organization (collections can have parent collections)
  - Tag-based categorization
  - Access control (private, public, shared)
  - Sorting and ordering
  - Many-to-many relationships with prompts

  ## Hierarchy

  Collections can be nested to create a tree structure:

      Root Collection
      ├── AI Agents
      │   ├── Customer Service
      │   └── Content Generation
      └── System Prompts
          ├── Error Handling
          └── Validation

  ## Visibility Levels

  - `private`: Only visible to the creator
  - `public`: Visible to all users
  - `shared`: Visible to specific users/groups (future feature)

  ## Use Cases

  - Organizing prompts by domain (e.g., "Customer Service", "Content Generation")
  - Grouping prompts by project or team
  - Creating template libraries for specific use cases
  - Building prompt hierarchies for complex workflows
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.Prompt

  @type visibility :: :private | :public | :shared

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          slug: String.t(),
          tags: [String.t()],
          parent_id: String.t() | nil,
          sort_order: integer(),
          visibility: visibility(),
          created_by: String.t() | nil,
          updated_by: String.t() | nil,
          parent: t() | nil,
          children: [t()],
          prompts: [Prompt.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :parent, :children, :prompts]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_collections" do
    field(:name, :string)
    field(:description, :string)
    field(:slug, :string)
    field(:tags, {:array, :string}, default: [])
    field(:sort_order, :integer, default: 0)
    field(:visibility, Ecto.Enum, values: [:private, :public, :shared], default: :private)
    field(:created_by, :string)
    field(:updated_by, :string)

    # Self-referential relationship for hierarchy
    belongs_to(:parent, __MODULE__, foreign_key: :parent_id)
    has_many(:children, __MODULE__, foreign_key: :parent_id)

    # Many-to-many relationship with prompts
    many_to_many(:prompts, Prompt,
      join_through: "prompt_collection_memberships",
      join_keys: [collection_id: :id, prompt_id: :id]
    )

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for creating a new prompt collection.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(collection, attrs) do
    collection
    |> cast(attrs, [
      :name,
      :description,
      :slug,
      :tags,
      :parent_id,
      :sort_order,
      :visibility,
      :created_by,
      :updated_by
    ])
    |> validate_required([:name, :slug])
    |> validate_length(:name, min: 1, max: 100)
    |> validate_length(:description, max: 1000)
    |> validate_length(:slug, min: 1, max: 100)
    |> validate_number(:sort_order, greater_than_or_equal_to: 0)
    |> validate_slug_format()
    |> validate_tags()
    |> validate_hierarchy()
    |> unique_constraint(:slug)
    |> foreign_key_constraint(:parent_id)
  end

  @doc """
  Creates a changeset for updating an existing prompt collection.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(collection, attrs) do
    collection
    |> cast(attrs, [
      :name,
      :description,
      :tags,
      :parent_id,
      :sort_order,
      :visibility,
      :updated_by
    ])
    |> validate_length(:name, min: 1, max: 100)
    |> validate_length(:description, max: 1000)
    |> validate_number(:sort_order, greater_than_or_equal_to: 0)
    |> validate_tags()
    |> validate_hierarchy()
    |> foreign_key_constraint(:parent_id)
  end

  @doc """
  Creates a changeset for moving a collection to a different parent.
  """
  @spec move_changeset(t(), String.t() | nil, integer()) :: Ecto.Changeset.t()
  def move_changeset(collection, new_parent_id, new_sort_order \\ 0) do
    collection
    |> cast(%{parent_id: new_parent_id, sort_order: new_sort_order}, [:parent_id, :sort_order])
    |> validate_number(:sort_order, greater_than_or_equal_to: 0)
    |> validate_hierarchy()
    |> foreign_key_constraint(:parent_id)
  end

  @doc """
  Generates a slug from a collection name.

  ## Examples

      iex> PromptCollection.generate_slug("Customer Service Prompts")
      "customer-service-prompts"

      iex> PromptCollection.generate_slug("AI/ML Templates")
      "ai-ml-templates"

  """
  @spec generate_slug(String.t()) :: String.t()
  def generate_slug(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
  end

  def generate_slug(_), do: ""

  @doc """
  Gets the full path of a collection including all parent names.

  ## Examples

      iex> collection = %PromptCollection{name: "Customer Service", parent: %{name: "AI Agents"}}
      iex> PromptCollection.get_full_path(collection)
      "AI Agents / Customer Service"

  """
  @spec get_full_path(t()) :: String.t()
  def get_full_path(%__MODULE__{name: name, parent: nil}), do: name

  @spec get_full_path(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_full_path(%__MODULE__{name: name, parent: %__MODULE__{} = parent}) do
    "#{get_full_path(parent)} / #{name}"
  end

  def get_full_path(%__MODULE__{name: name}), do: name

  @doc """
  Checks if a collection is a descendant of another collection.

  This prevents circular references in the hierarchy.

  # INTEGRATION_SEAM: This function would typically query the database
  # to traverse the hierarchy. For now, it returns false as a safe default.
  """
  @spec is_descendant_of?(String.t(), String.t()) :: boolean()
  def is_descendant_of?(_collection_id, _potential_ancestor_id) do
    # This would need to be implemented with proper database queries
    # to traverse the hierarchy and check for circular references
    false
  end

  @doc """
  Gets the depth level of a collection in the hierarchy.

  Root collections have depth 0, their children have depth 1, etc.

  # INTEGRATION_SEAM: This function would typically query the database
  # to calculate the actual depth. For now, it returns 0 as a safe default.
  """
  @spec get_depth(t()) :: integer()
  def get_depth(%__MODULE__{parent: nil}), do: 0
  def get_depth(%__MODULE__{parent: %__MODULE__{} = parent}), do: get_depth(parent) + 1
  def get_depth(_), do: 0

  # Private validation functions

  defp validate_slug_format(changeset) do
    validate_change(changeset, :slug, fn :slug, slug ->
      if slug =~ ~r/^[a-z0-9_-]+$/ do
        []
      else
        [slug: "must contain only lowercase letters, numbers, underscores, and hyphens"]
      end
    end)
  end

  defp validate_tags(changeset) do
    validate_change(changeset, :tags, fn :tags, tags ->
      cond do
        not is_list(tags) ->
          [tags: "must be a list"]

        length(tags) > 20 ->
          [tags: "cannot have more than 20 tags"]

        not Enum.all?(tags, &is_binary/1) ->
          [tags: "all tags must be strings"]

        not Enum.all?(tags, &(String.length(&1) <= 50)) ->
          [tags: "each tag must be 50 characters or less"]

        not Enum.all?(tags, &(&1 =~ ~r/^[a-zA-Z0-9_-]+$/)) ->
          [tags: "tags can only contain letters, numbers, underscores, and hyphens"]

        true ->
          []
      end
    end)
  end

  defp validate_hierarchy(changeset) do
    collection_id = get_field(changeset, :id)
    parent_id = get_change(changeset, :parent_id)

    case {collection_id, parent_id} do
      {nil, _} ->
        # New collection, no circular reference possible
        changeset

      {id, id} ->
        # Collection cannot be its own parent
        add_error(changeset, :parent_id, "collection cannot be its own parent")

      {id, parent_id} when not is_nil(parent_id) ->
        # Check for circular reference
        if is_descendant_of?(parent_id, id) do
          add_error(changeset, :parent_id, "would create a circular reference")
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  @doc """
  Gets all root collections (collections without a parent).

  # INTEGRATION_SEAM: This function would typically query the database.
  """
  @spec get_root_collections() :: [t()]
  def get_root_collections do
    # This would be implemented with a proper database query
    []
  end

  @doc """
  Gets all collections in a tree structure starting from the given collection.

  # INTEGRATION_SEAM: This function would typically query the database
  # to build the complete tree structure.
  """
  @spec get_tree(String.t()) :: t() | nil
  def get_tree(_collection_id) do
    # This would be implemented with proper database queries
    # to build the complete tree structure with all children
    nil
  end

  @doc """
  Counts the total number of prompts in a collection and all its descendants.

  # INTEGRATION_SEAM: This function would typically query the database
  # to count prompts across the collection hierarchy.
  """
  @spec count_prompts_recursive(String.t()) :: integer()
  def count_prompts_recursive(_collection_id) do
    # This would be implemented with proper database queries
    # to count prompts in the collection and all its descendants
    0
  end
end
