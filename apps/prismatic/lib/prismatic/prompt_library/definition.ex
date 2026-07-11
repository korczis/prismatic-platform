defmodule Prismatic.PromptLibrary.Definition do
  @moduledoc """
  Canonical Prompt Library definition (Phase 1).

  A `Definition` is the stable, human-addressable identity of a prompt: its
  `slug`, `name`, `category`, ownership/visibility metadata and lifecycle
  `status`. The actual executable content lives in immutable
  `Prismatic.PromptLibrary.Version` rows; a definition points at its currently
  selected default via `default_version_id`.

  This is a NEW, distinctly-named table (`prompt_library_definitions`) that does
  NOT collide with any of the ~9 pre-existing overlapping prompt systems audited
  in `docs/architecture/prompt-library-current-state.md`. Consolidation of the
  legacy `prompts` / `llm_prompts` tables is deliberately deferred to a later
  phase.

  ## Lifecycle status

  Legal `status` transitions (enforced by `status_transition_changeset/2`):

      draft      -> active
      active     -> deprecated
      active     -> archived
      deprecated -> archived

  Any other transition is rejected.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Prismatic.PromptLibrary.Version

  @statuses ~w(draft active deprecated archived)
  @visibilities ~w(private workspace platform)

  # Allowed lifecycle transitions: from => [permitted next states]
  @status_transitions %{
    "draft" => ["active"],
    "active" => ["deprecated", "archived"],
    "deprecated" => ["archived"],
    "archived" => []
  }

  @type t :: %__MODULE__{
          id: String.t(),
          slug: String.t(),
          name: String.t(),
          description: String.t() | nil,
          category: String.t(),
          tags: [String.t()],
          status: String.t(),
          visibility: String.t(),
          owner_id: String.t() | nil,
          tenant_id: String.t() | nil,
          default_version_id: String.t() | nil,
          default_version: Version.t() | Ecto.Association.NotLoaded.t() | nil,
          versions: [Version.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_library_definitions" do
    field :slug, :string
    field :name, :string
    field :description, :string
    field :category, :string
    field :tags, {:array, :string}, default: []
    field :status, :string, default: "draft"
    field :visibility, :string, default: "private"
    field :owner_id, :binary_id
    field :tenant_id, :string
    field :default_version_id, :binary_id

    has_many :versions, Version, foreign_key: :prompt_definition_id

    belongs_to :default_version, Version,
      foreign_key: :default_version_id,
      define_field: false

    timestamps(type: :utc_datetime_usec)
  end

  @castable_fields [
    :slug,
    :name,
    :description,
    :category,
    :tags,
    :status,
    :visibility,
    :owner_id,
    :tenant_id,
    :default_version_id
  ]

  @doc """
  Changeset for creating/updating a definition.

  Note: this changeset does NOT enforce lifecycle transition legality for
  `status` — it only validates that `status` is a member of the allowed set.
  Use `status_transition_changeset/2` to move an existing definition between
  lifecycle states.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(definition, attrs) do
    definition
    |> cast(attrs, @castable_fields)
    |> validate_required([:slug, :name, :category])
    |> validate_slug_format()
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:visibility, @visibilities)
    |> validate_tags()
    |> unique_constraint([:tenant_id, :slug],
      name: :prompt_library_definitions_tenant_slug_index
    )
    |> foreign_key_constraint(:default_version_id)
  end

  @doc """
  Changeset that moves an existing definition to a new lifecycle `status`,
  validating that the transition is legal.

  Legal transitions: `draft->active`, `active->deprecated`, `active->archived`,
  `deprecated->archived`. Any other transition (including no-op self-transitions
  and backward moves such as `active->draft`) makes the changeset invalid with
  an error on `:status`.
  """
  @spec status_transition_changeset(t(), map()) :: Ecto.Changeset.t()
  def status_transition_changeset(%__MODULE__{} = definition, attrs) do
    from = definition.status

    definition
    |> cast(attrs, [:status])
    |> validate_required([:status])
    |> validate_inclusion(:status, @statuses)
    |> validate_transition(from)
  end

  @doc "Returns the list of valid status strings."
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc "Returns the list of valid visibility strings."
  @spec visibilities() :: [String.t()]
  def visibilities, do: @visibilities

  # --- private ---

  defp validate_transition(changeset, from) do
    case get_change(changeset, :status) do
      nil ->
        # No status change requested → treat as invalid (nothing to transition).
        add_error(changeset, :status, "no status transition provided")

      to ->
        allowed = Map.get(@status_transitions, from, [])

        if to in allowed do
          changeset
        else
          add_error(
            changeset,
            :status,
            "invalid status transition from #{inspect(from)} to #{inspect(to)}",
            validation: :invalid_status_transition,
            from: from,
            to: to
          )
        end
    end
  end

  defp validate_slug_format(changeset) do
    validate_change(changeset, :slug, fn :slug, slug ->
      if slug =~ ~r/^[a-z0-9_.-]+$/ do
        []
      else
        [
          slug: "must contain only lowercase letters, numbers, hyphens, underscores, and dots"
        ]
      end
    end)
  end

  defp validate_tags(changeset) do
    validate_change(changeset, :tags, fn :tags, tags ->
      cond do
        not is_list(tags) -> [tags: "must be a list"]
        not Enum.all?(tags, &is_binary/1) -> [tags: "all tags must be strings"]
        true -> []
      end
    end)
  end
end
