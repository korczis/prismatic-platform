defmodule Prismatic.PromptLibrary.Version do
  @moduledoc """
  Canonical Prompt Library version (Phase 1).

  A `Version` holds the **executable** content of a prompt at a point in time:
  the message templates, the typed `variable_schema`, `defaults`,
  `execution_defaults` and an optional `output_contract`. Versions are
  **immutable once published** — a `draft` version transitions exactly once to
  `published` (computing its deterministic `content_hash`), and published rows
  are never edited (later a new draft supersedes them).

  This is a NEW, distinctly-named table (`prompt_library_versions`) that does
  NOT collide with the legacy `prompt_versions` / `llm_prompt_versions` tables
  audited in `docs/architecture/prompt-library-current-state.md`.

  ## Variable schema shape

  `variable_schema` is a map of `variable_name => spec_map`, where each
  `spec_map` MUST contain at minimum a `"type"` key drawn from the closed set in
  `variable_types/0`. This is validated at the changeset level (not merely by a
  DB constraint) by `changeset/2`.

  ## State machine

      draft      -> published   (via publish_changeset/2, computes content_hash)
      published  -> superseded  (a later phase, when a newer version replaces it)
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Prismatic.PromptLibrary.ContentHash
  alias Prismatic.PromptLibrary.Definition

  @states ~w(draft published superseded)

  @variable_types ~w(
    string text integer float decimal boolean enum list map json
    date datetime uuid url email
  )

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_definition_id: String.t(),
          prompt_definition: Definition.t() | Ecto.Association.NotLoaded.t() | nil,
          version: String.t(),
          schema_version: integer(),
          system_template: String.t() | nil,
          developer_template: String.t() | nil,
          user_template: String.t(),
          assistant_prefill_template: String.t() | nil,
          variable_schema: map(),
          defaults: map(),
          execution_defaults: map(),
          output_contract: map() | nil,
          examples: [map()],
          changelog: String.t() | nil,
          content_hash: String.t() | nil,
          state: String.t(),
          published_at: DateTime.t() | nil,
          published_by: String.t() | nil,
          inserted_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_library_versions" do
    belongs_to :prompt_definition, Definition

    field :version, :string
    field :schema_version, :integer, default: 1
    field :system_template, :string
    field :developer_template, :string
    field :user_template, :string
    field :assistant_prefill_template, :string
    field :variable_schema, :map, default: %{}
    field :defaults, :map, default: %{}
    field :execution_defaults, :map, default: %{}
    field :output_contract, :map
    field :examples, {:array, :map}, default: []
    field :changelog, :string
    field :content_hash, :string
    field :state, :string, default: "draft"
    field :published_at, :utc_datetime_usec
    field :published_by, :string

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @castable_fields [
    :prompt_definition_id,
    :version,
    :schema_version,
    :system_template,
    :developer_template,
    :user_template,
    :assistant_prefill_template,
    :variable_schema,
    :defaults,
    :execution_defaults,
    :output_contract,
    :examples,
    :changelog
  ]

  @doc """
  Changeset for creating a draft version.

  `user_template` is required; every other content field is optional. The
  `variable_schema` (when present) is validated to be a map whose every value is
  itself a map containing at minimum a `"type"` key from `variable_types/0`.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(version, attrs) do
    version
    |> cast(attrs, @castable_fields)
    |> validate_required([:prompt_definition_id, :version, :user_template])
    |> validate_number(:schema_version, greater_than: 0)
    |> validate_inclusion(:state, @states)
    |> validate_variable_schema()
    |> assoc_constraint(:prompt_definition)
    |> unique_constraint([:prompt_definition_id, :version],
      name: :prompt_library_versions_definition_version_index
    )
  end

  @doc """
  Changeset that publishes a `draft` version.

  It is only valid when the version's current `state == "draft"`. It computes a
  deterministic `content_hash` over the executable content (see
  `Prismatic.PromptLibrary.ContentHash`), and sets `state: "published"`,
  `published_at` and (optionally) `published_by`. It never mutates any other
  version — immutability is preserved because publishing only ever happens once,
  on the draft->published edge.

  Publishing an already-published (or superseded) version yields an invalid
  changeset with an error on `:state`.

  ## Options / attrs

  `attrs` may carry `:published_by` (or `"published_by"`).
  """
  @spec publish_changeset(t(), map()) :: Ecto.Changeset.t()
  def publish_changeset(%__MODULE__{} = version, attrs \\ %{}) do
    changeset =
      version
      |> cast(attrs, [:published_by])
      |> validate_required([:user_template])
      |> validate_variable_schema()

    if version.state == "draft" do
      changeset
      |> put_change(:state, "published")
      |> put_change(:published_at, DateTime.utc_now())
      |> put_change(:content_hash, ContentHash.compute(version))
    else
      add_error(
        changeset,
        :state,
        "can only publish a draft version (current state: #{inspect(version.state)})",
        validation: :invalid_status_transition
      )
    end
  end

  @doc "Returns the list of valid version state strings."
  @spec states() :: [String.t()]
  def states, do: @states

  @doc "Returns the closed set of valid variable-schema type strings."
  @spec variable_types() :: [String.t()]
  def variable_types, do: @variable_types

  # --- private ---

  defp validate_variable_schema(changeset) do
    case fetch_variable_schema(changeset) do
      :no_change ->
        changeset

      {:ok, schema} when is_map(schema) ->
        case invalid_variable_entries(schema) do
          [] ->
            changeset

          errors ->
            add_error(
              changeset,
              :variable_schema,
              "invalid variable schema: #{Enum.join(errors, "; ")}",
              validation: :invalid_variable_schema
            )
        end

      {:ok, _not_a_map} ->
        add_error(changeset, :variable_schema, "must be a map",
          validation: :invalid_variable_schema
        )
    end
  end

  defp fetch_variable_schema(changeset) do
    case fetch_field(changeset, :variable_schema) do
      {_source, value} -> {:ok, value}
      :error -> :no_change
    end
  end

  # Returns a list of human-readable error strings; empty when the schema is valid.
  defp invalid_variable_entries(schema) do
    Enum.reduce(schema, [], fn {name, spec}, acc ->
      cond do
        not is_map(spec) ->
          ["variable #{inspect(name)} spec must be a map" | acc]

        not has_type_key?(spec) ->
          ["variable #{inspect(name)} is missing a \"type\" key" | acc]

        not valid_type?(fetch_type(spec)) ->
          [
            "variable #{inspect(name)} has unknown type #{inspect(fetch_type(spec))}"
            | acc
          ]

        true ->
          acc
      end
    end)
    |> Enum.reverse()
  end

  defp has_type_key?(spec), do: Map.has_key?(spec, "type") or Map.has_key?(spec, :type)

  defp fetch_type(spec), do: Map.get(spec, "type", Map.get(spec, :type))

  defp valid_type?(type) when is_binary(type), do: type in @variable_types
  defp valid_type?(type) when is_atom(type), do: Atom.to_string(type) in @variable_types
  defp valid_type?(_), do: false
end
