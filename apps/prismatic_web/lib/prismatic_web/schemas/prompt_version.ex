defmodule PrismaticWeb.Schemas.PromptVersion do
  @moduledoc """
  Schema for Prompt Versions - immutable snapshots of prompts.

  PromptVersions store immutable snapshots of prompts when they are published,
  providing a complete audit trail and rollback capabilities. Each version
  captures the full state of the prompt at the time of publication.

  ## Version Numbering

  Uses semantic versioning (semver) format: MAJOR.MINOR.PATCH

  - MAJOR: Breaking changes to prompt structure or behavior
  - MINOR: New features or significant content changes
  - PATCH: Bug fixes, typos, or minor content updates

  ## Immutability

  Once created, prompt versions are never modified. This ensures:
  - Complete audit trail of all changes
  - Ability to rollback to any previous version
  - Reproducible prompt execution for compliance
  - Historical analysis of prompt evolution

  ## Checksum

  Each version includes a SHA-256 checksum of the content to ensure integrity
  and detect any unauthorized modifications.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.Prompt

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t(),
          version_number: String.t(),
          title: String.t(),
          description: String.t() | nil,
          body: String.t(),
          tags: [String.t()],
          variables: map(),
          engine: String.t(),
          published_by: String.t() | nil,
          change_summary: String.t() | nil,
          checksum: String.t(),
          prompt: Prompt.t() | nil,
          inserted_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :prompt]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_versions" do
    field(:version_number, :string)
    field(:title, :string)
    field(:description, :string)
    field(:body, :string)
    field(:tags, {:array, :string}, default: [])
    field(:variables, :map, default: %{})
    field(:engine, :string)
    field(:published_by, :string)
    field(:change_summary, :string)
    field(:checksum, :string)

    belongs_to(:prompt, Prompt, foreign_key: :prompt_id)

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc """
  Creates a changeset for creating a new prompt version.

  This is typically called when publishing a prompt to create an immutable snapshot.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(version, attrs) do
    version
    |> cast(attrs, [
      :prompt_id,
      :version_number,
      :title,
      :description,
      :body,
      :tags,
      :variables,
      :engine,
      :published_by,
      :change_summary
    ])
    |> validate_required([:prompt_id, :version_number, :title, :body, :engine])
    |> validate_length(:version_number, min: 5, max: 20)
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:body, min: 1, max: 100_000)
    |> validate_length(:change_summary, max: 2000)
    |> validate_version_format()
    |> validate_engine()
    |> validate_tags()
    |> generate_checksum()
    |> unique_constraint([:prompt_id, :version_number])
    |> foreign_key_constraint(:prompt_id)
  end

  @doc """
  Creates a version snapshot from a prompt.

  Takes a prompt and creates an immutable version snapshot with the specified
  version number and metadata.

  ## Examples

      iex> prompt = %Prompt{title: "Test", body: "Hello {{name}}", engine: "eex"}
      iex> PromptVersion.from_prompt(prompt, "1.0.0", "user123", "Initial version")
      %Ecto.Changeset{...}

  """
  @spec from_prompt(Prompt.t(), String.t(), String.t() | nil, String.t() | nil) ::
          Ecto.Changeset.t()
  @spec from_prompt(term(), term(), term()) :: term()
  def from_prompt(%Prompt{} = prompt, version_number, published_by \\ nil, change_summary \\ nil) do
    attrs = %{
      prompt_id: prompt.id,
      version_number: version_number,
      title: prompt.title,
      description: prompt.description,
      body: prompt.body,
      tags: prompt.tags || [],
      variables: prompt.variables || %{},
      engine: prompt.engine,
      published_by: published_by,
      change_summary: change_summary
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Generates the next semantic version number based on the change type.

  ## Examples

      iex> PromptVersion.next_version("1.0.0", :patch)
      "1.0.1"

      iex> PromptVersion.next_version("1.0.0", :minor)
      "1.1.0"

      iex> PromptVersion.next_version("1.0.0", :major)
      "2.0.0"

  """
  @spec next_version(String.t(), :major | :minor | :patch) :: String.t()
  def next_version(current_version, change_type) do
    case parse_version(current_version) do
      {:ok, {major, minor, patch}} ->
        case change_type do
          :major -> "#{major + 1}.0.0"
          :minor -> "#{major}.#{minor + 1}.0"
          :patch -> "#{major}.#{minor}.#{patch + 1}"
        end

      {:error, _} ->
        "1.0.0"
    end
  end

  @doc """
  Gets the latest version number for a prompt.

  Returns the highest semantic version number for the given prompt ID.
  """
  @spec latest_version_number(String.t()) :: String.t() | nil
  def latest_version_number(_prompt_id) do
    # INTEGRATION_SEAM: This would typically query the database
    # For now, return a default version
    "1.0.0"
  end

  # Private validation functions

  defp validate_version_format(changeset) do
    validate_change(changeset, :version_number, fn :version_number, version ->
      case parse_version(version) do
        {:ok, _} -> []
        {:error, reason} -> [version_number: reason]
      end
    end)
  end

  defp validate_engine(changeset) do
    valid_engines = ["eex", "liquid", "mustache", "handlebars", "plain"]

    validate_change(changeset, :engine, fn :engine, engine ->
      if engine in valid_engines do
        []
      else
        [engine: "must be one of: #{Enum.join(valid_engines, ", ")}"]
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

  defp generate_checksum(changeset) do
    case {get_change(changeset, :body), get_change(changeset, :title)} do
      {nil, nil} ->
        changeset

      {body, title} ->
        content = "#{title || get_field(changeset, :title)}:#{body || get_field(changeset, :body)}"
        checksum = :sha256 |> :crypto.hash(content) |> Base.encode16(case: :lower)
        put_change(changeset, :checksum, checksum)
    end
  end

  defp parse_version(version) when is_binary(version) do
    case String.split(version, ".") do
      [major_str, minor_str, patch_str] ->
        with {major, ""} <- Integer.parse(major_str),
             {minor, ""} <- Integer.parse(minor_str),
             {patch, ""} <- Integer.parse(patch_str),
             true <- major >= 0 and minor >= 0 and patch >= 0 do
          {:ok, {major, minor, patch}}
        else
          _ -> {:error, "must be in format MAJOR.MINOR.PATCH with non-negative integers"}
        end

      _ ->
        {:error, "must be in format MAJOR.MINOR.PATCH"}
    end
  end

  defp parse_version(_), do: {:error, "must be a string"}

  @doc """
  Compares two version numbers.

  Returns:
  - `:gt` if version1 > version2
  - `:lt` if version1 < version2
  - `:eq` if version1 == version2
  - `:error` if either version is invalid

  ## Examples

      iex> PromptVersion.compare_versions("2.0.0", "1.9.9")
      :gt

      iex> PromptVersion.compare_versions("1.0.0", "1.0.1")
      :lt

      iex> PromptVersion.compare_versions("1.0.0", "1.0.0")
      :eq

  """
  @spec compare_versions(String.t(), String.t()) :: :gt | :lt | :eq | :error
  def compare_versions(version1, version2) do
    with {:ok, {maj1, min1, pat1}} <- parse_version(version1),
         {:ok, {maj2, min2, pat2}} <- parse_version(version2) do
      cond do
        maj1 > maj2 -> :gt
        maj1 < maj2 -> :lt
        min1 > min2 -> :gt
        min1 < min2 -> :lt
        pat1 > pat2 -> :gt
        pat1 < pat2 -> :lt
        true -> :eq
      end
    else
      _ -> :error
    end
  end
end
