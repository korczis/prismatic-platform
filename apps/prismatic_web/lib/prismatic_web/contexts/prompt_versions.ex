defmodule PrismaticWeb.Contexts.PromptVersions do
  @moduledoc """
  Business logic context for Prompt Version management in the Prompt Hub system.

  This context handles version creation, comparison, rollback functionality, and
  version history tracking. It provides immutable snapshots of prompts for
  audit trails and rollback capabilities.

  ## Features

  - Version creation on prompt publish
  - Version comparison and diff functionality
  - Rollback to previous versions
  - Version history and metadata tracking
  - Semantic versioning support
  - Checksum validation for integrity

  ## Usage

      # Create a version snapshot
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123", "Initial release")

      # Compare versions
      {:ok, diff} = PromptVersions.compare_versions(version1, version2)

      # Rollback to previous version
      {:ok, prompt} = PromptVersions.rollback_to_version(prompt, version_id, "user123")

  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptVersion

  @type version_filters :: %{
          optional(:prompt_id) => String.t(),
          optional(:published_by) => String.t(),
          optional(:version_pattern) => String.t()
        }

  @type diff_result :: %{
          title_changed: boolean(),
          description_changed: boolean(),
          body_changed: boolean(),
          tags_changed: boolean(),
          variables_changed: boolean(),
          engine_changed: boolean(),
          changes: map()
        }

  @doc """
  Creates a new version snapshot from a prompt.

  Creates an immutable version record with all prompt data at the time of creation.
  Generates a checksum for integrity verification.

  ## Examples

      iex> PromptVersions.create_version(prompt, "1.0.0", "user123", "Initial version")
      {:ok, %PromptVersion{version_number: "1.0.0", checksum: "abc123..."}}

      iex> PromptVersions.create_version(prompt, "invalid", "user123")
      {:error, %Ecto.Changeset{}}

  """
  @spec create_version(Prompt.t(), String.t(), String.t() | nil, String.t() | nil) ::
          {:ok, PromptVersion.t()} | {:error, Ecto.Changeset.t()}
  @spec create_version(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_version(%Prompt{} = prompt, version_number, published_by \\ nil, change_summary \\ nil) do
    prompt
    |> PromptVersion.from_prompt(version_number, published_by, change_summary)
    |> Repo.insert()
  end

  @doc """
  Gets a version by ID with optional preloading.

  ## Examples

      iex> PromptVersions.get_version("version-id")
      %PromptVersion{}

      iex> PromptVersions.get_version("version-id", [:prompt])
      %PromptVersion{prompt: %Prompt{}}

      iex> PromptVersions.get_version("nonexistent")
      nil

  """
  @spec get_version(String.t(), [atom()]) :: PromptVersion.t() | nil
  def get_version(id, preload \\ []) do
    PromptVersion
    |> preload(^preload)
    |> Repo.get(id)
  end

  @doc """
  Gets a specific version by prompt ID and version number.

  ## Examples

      iex> PromptVersions.get_version_by_number("prompt-id", "1.0.0")
      %PromptVersion{}

      iex> PromptVersions.get_version_by_number("prompt-id", "nonexistent")
      nil

  """
  @spec get_version_by_number(String.t(), String.t()) :: PromptVersion.t() | nil
  def get_version_by_number(prompt_id, version_number) do
    PromptVersion
    |> where([v], v.prompt_id == ^prompt_id and v.version_number == ^version_number)
    |> Repo.one()
  end

  @doc """
  Lists all versions for a prompt with optional filtering and sorting.

  ## Examples

      iex> PromptVersions.list_versions("prompt-id")
      [%PromptVersion{}, ...]

      iex> PromptVersions.list_versions("prompt-id", %{published_by: "user123"})
      [%PromptVersion{}, ...]

  """
  @spec list_versions(String.t(), version_filters()) :: [PromptVersion.t()]
  def list_versions(prompt_id, filters \\ %{}) do
    PromptVersion
    |> where([v], v.prompt_id == ^prompt_id)
    |> apply_version_filters(filters)
    |> order_by([v], desc: v.inserted_at)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets the latest version for a prompt.

  ## Examples

      iex> PromptVersions.get_latest_version("prompt-id")
      %PromptVersion{version_number: "2.1.0"}

      iex> PromptVersions.get_latest_version("nonexistent")
      nil

  """
  @spec get_latest_version(String.t()) :: PromptVersion.t() | nil
  def get_latest_version(prompt_id) do
    PromptVersion
    |> where([v], v.prompt_id == ^prompt_id)
    |> order_by([v], desc: v.inserted_at)
    |> limit(1)
    |> Repo.one()
  end

  @doc """
  Compares two versions and returns a detailed diff.

  Analyzes differences between two versions including content changes,
  metadata changes, and variable modifications.

  ## Examples

      iex> PromptVersions.compare_versions(version1, version2)
      {:ok, %{
        title_changed: true,
        body_changed: false,
        changes: %{title: {old: "Old Title", new: "New Title"}}
      }}

  """
  @spec compare_versions(PromptVersion.t(), PromptVersion.t()) :: {:ok, diff_result()}
  def compare_versions(%PromptVersion{} = version1, %PromptVersion{} = version2) do
    diff = %{
      title_changed: version1.title != version2.title,
      description_changed: version1.description != version2.description,
      body_changed: version1.body != version2.body,
      tags_changed: version1.tags != version2.tags,
      variables_changed: version1.variables != version2.variables,
      engine_changed: version1.engine != version2.engine,
      changes: build_changes_map(version1, version2)
    }

    {:ok, diff}
  end

  @doc """
  Rolls back a prompt to a specific version.

  Updates the prompt with the content from the specified version,
  creating a new version record for the rollback operation.

  ## Examples

      iex> PromptVersions.rollback_to_version(prompt, version_id, "user123")
      {:ok, %Prompt{body: "restored content", version: 3}}

      iex> PromptVersions.rollback_to_version(prompt, "nonexistent", "user123")
      {:error, "Version not found"}

  """
  @spec rollback_to_version(Prompt.t(), String.t(), String.t() | nil) ::
          {:ok, Prompt.t()} | {:error, String.t() | Ecto.Changeset.t()}
  @spec rollback_to_version(term(), term(), term()) :: term()
  def rollback_to_version(%Prompt{} = prompt, version_id, updated_by \\ nil) do
    case get_version(version_id) do
      nil ->
        {:error, "Version not found"}

      %PromptVersion{prompt_id: prompt_id} = _version when prompt_id != prompt.id ->
        {:error, "Version does not belong to this prompt"}

      %PromptVersion{} = version ->
        perform_rollback(prompt, version, updated_by)
    end
  end

  @doc """
  Gets version history for a prompt with pagination.

  Returns versions in reverse chronological order (newest first).

  ## Examples

      iex> PromptVersions.get_version_history("prompt-id", %{page: 1, page_size: 10})
      [%PromptVersion{}, ...]

  """
  @spec get_version_history(String.t(), map()) :: [PromptVersion.t()]
  def get_version_history(prompt_id, opts \\ %{}) do
    page = Map.get(opts, :page, 1)
    page_size = Map.get(opts, :page_size, 20)
    offset = (page - 1) * page_size

    PromptVersion
    |> where([v], v.prompt_id == ^prompt_id)
    |> order_by([v], desc: v.inserted_at)
    |> limit(^page_size)
    |> offset(^offset)
    |> Repo.all()
  end

  @doc """
  Counts total versions for a prompt.

  ## Examples

      iex> PromptVersions.count_versions("prompt-id")
      5

  """
  @spec count_versions(String.t()) :: integer()
  def count_versions(prompt_id) do
    PromptVersion
    |> where([v], v.prompt_id == ^prompt_id)
    |> select([v], count(v.id))
    |> Repo.one()
  end

  @doc """
  Validates version checksum integrity.

  Recalculates the checksum for a version and compares it with the stored value.

  ## Examples

      iex> PromptVersions.validate_checksum(version)
      :ok

      iex> PromptVersions.validate_checksum(corrupted_version)
      {:error, "Checksum mismatch"}

  """
  @spec validate_checksum(PromptVersion.t()) :: :ok | {:error, String.t()}
  def validate_checksum(%PromptVersion{} = version) do
    content = "#{version.title}:#{version.body}"
    calculated_checksum = :sha256 |> :crypto.hash(content) |> Base.encode16(case: :lower)

    if calculated_checksum == version.checksum do
      :ok
    else
      {:error, "Checksum mismatch"}
    end
  end

  @doc """
  Gets the next semantic version number based on change type.

  ## Examples

      iex> PromptVersions.get_next_version("prompt-id", :patch)
      "1.0.1"

      iex> PromptVersions.get_next_version("prompt-id", :minor)
      "1.1.0"

      iex> PromptVersions.get_next_version("prompt-id", :major)
      "2.0.0"

  """
  @spec get_next_version(String.t(), :major | :minor | :patch) :: String.t()
  def get_next_version(prompt_id, change_type) do
    case get_latest_version(prompt_id) do
      nil ->
        "1.0.0"

      %PromptVersion{version_number: current} ->
        PromptVersion.next_version(current, change_type)
    end
  end

  @doc """
  Deletes a version (admin operation).

  This is a destructive operation that should only be used in exceptional cases.
  Versions are meant to be immutable for audit purposes.

  ## Examples

      iex> PromptVersions.delete_version(version)
      {:ok, %PromptVersion{}}

  """
  @spec delete_version(PromptVersion.t()) :: {:ok, PromptVersion.t()} | {:error, Ecto.Changeset.t()}
  def delete_version(%PromptVersion{} = version) do
    Repo.delete(version)
  end

  @doc """
  Gets version statistics for a prompt.

  Returns statistics about version history including total versions,
  most active contributor, and version frequency.

  ## Examples

      iex> PromptVersions.get_version_stats("prompt-id")
      %{
        total_versions: 5,
        most_active_contributor: "user123",
        avg_days_between_versions: 12.5,
        first_version_date: ~D[2024-01-01],
        latest_version_date: ~D[2024-02-15]
      }

  """
  @spec get_version_stats(String.t()) :: map()
  def get_version_stats(prompt_id) do
    versions = list_versions(prompt_id)

    case versions do
      [] ->
        %{
          total_versions: 0,
          most_active_contributor: nil,
          avg_days_between_versions: 0,
          first_version_date: nil,
          latest_version_date: nil
        }

      versions ->
        contributors =
          versions
          |> Enum.map(& &1.published_by)
          |> Enum.filter(& &1)
          |> Enum.frequencies()

        most_active =
          case contributors do
            empty when empty == %{} -> nil
            contributors -> contributors |> Enum.max_by(fn {_user, count} -> count end) |> elem(0)
          end

        sorted_versions = Enum.sort_by(versions, & &1.inserted_at, DateTime)
        first_date = DateTime.to_date(List.first(sorted_versions).inserted_at)
        latest_date = DateTime.to_date(List.last(sorted_versions).inserted_at)

        avg_days =
          if length(versions) > 1 do
            Date.diff(latest_date, first_date) / (length(versions) - 1)
          else
            0
          end

        %{
          total_versions: length(versions),
          most_active_contributor: most_active,
          avg_days_between_versions: avg_days,
          first_version_date: first_date,
          latest_version_date: latest_date
        }
    end
  end

  # Private helper functions

  defp apply_version_filters(query, filters) do
    Enum.reduce(filters, query, fn {key, value}, acc ->
      apply_version_filter(acc, key, value)
    end)
  end

  defp apply_version_filter(query, :published_by, published_by) when is_binary(published_by) do
    from(v in query, where: v.published_by == ^published_by)
  end

  defp apply_version_filter(query, :version_pattern, pattern) when is_binary(pattern) do
    from(v in query, where: ilike(v.version_number, ^"%#{pattern}%"))
  end

  defp apply_version_filter(query, _key, _value), do: query

  defp build_changes_map(version1, version2) do
    changes = %{}

    changes =
      if version1.title == version2.title do
        changes
      else
        Map.put(changes, :title, %{old: version1.title, new: version2.title})
      end

    changes =
      if version1.description == version2.description do
        changes
      else
        Map.put(changes, :description, %{old: version1.description, new: version2.description})
      end

    changes =
      if version1.body == version2.body do
        changes
      else
        Map.put(changes, :body, %{old: version1.body, new: version2.body})
      end

    changes =
      if version1.tags == version2.tags do
        changes
      else
        Map.put(changes, :tags, %{old: version1.tags, new: version2.tags})
      end

    changes =
      if version1.variables == version2.variables do
        changes
      else
        Map.put(changes, :variables, %{old: version1.variables, new: version2.variables})
      end

    if version1.engine == version2.engine do
      changes
    else
      Map.put(changes, :engine, %{old: version1.engine, new: version2.engine})
    end
  end

  defp perform_rollback(prompt, version, updated_by) do
    Repo.transaction(fn ->
      # Update prompt with version content
      rollback_attrs = %{
        title: version.title,
        description: version.description,
        body: version.body,
        tags: version.tags,
        variables: version.variables,
        engine: version.engine,
        updated_by: updated_by
      }

      case prompt
           |> Prompt.update_changeset(rollback_attrs)
           |> Repo.update() do
        {:ok, updated_prompt} ->
          # Create a new version for the rollback
          rollback_version_number = get_next_version(prompt.id, :patch)
          change_summary = "Rollback to version #{version.version_number}"

          case create_version(updated_prompt, rollback_version_number, updated_by, change_summary) do
            {:ok, _rollback_version} -> updated_prompt
            {:error, changeset} -> Repo.rollback(changeset)
          end

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end
end
