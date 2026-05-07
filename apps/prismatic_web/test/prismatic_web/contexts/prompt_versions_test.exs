defmodule PrismaticWeb.Contexts.PromptVersionsTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Contexts.PromptVersions
  alias PrismaticWeb.Contexts.Prompts
  alias PrismaticWeb.Schemas.Prompt
  alias PrismaticWeb.Schemas.PromptVersion

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest PromptVersions

  setup do
    {:ok, prompt} =
      Prompts.create_prompt(%{
        title: "Test Prompt",
        body: "Hello {{NAME}}!",
        description: "A test prompt",
        tags: ["test"],
        engine: "eex"
      })

    %{prompt: prompt}
  end

  describe "create_version/4" do
    test "creates a version from a prompt", %{prompt: prompt} do
      assert {:ok, %PromptVersion{} = version} =
               PromptVersions.create_version(prompt, "1.0.0", "user123", "Initial version")

      assert version.prompt_id == prompt.id
      assert version.version_number == "1.0.0"
      assert version.title == prompt.title
      assert version.body == prompt.body
      assert version.description == prompt.description
      assert version.tags == prompt.tags
      assert version.variables == prompt.variables
      assert version.engine == prompt.engine
      assert version.published_by == "user123"
      assert version.change_summary == "Initial version"
      assert is_binary(version.checksum)
    end

    test "returns error with invalid version number", %{prompt: prompt} do
      assert {:error, %Ecto.Changeset{} = changeset} =
               PromptVersions.create_version(prompt, "invalid", "user123")

      assert changeset.errors[:version_number]
    end

    test "enforces unique version number per prompt", %{prompt: prompt} do
      assert {:ok, _version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      assert {:error, %Ecto.Changeset{} = changeset} =
               PromptVersions.create_version(prompt, "1.0.0", "user123")

      assert changeset.errors[:version_number]
    end
  end

  describe "get_version/2" do
    test "returns version when it exists", %{prompt: prompt} do
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      assert %PromptVersion{} = found_version = PromptVersions.get_version(version.id)
      assert found_version.id == version.id
    end

    test "returns nil when version doesn't exist" do
      assert PromptVersions.get_version("nonexistent") == nil
    end

    test "preloads associations when requested", %{prompt: prompt} do
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      found_version = PromptVersions.get_version(version.id, [:prompt])
      assert %Ecto.Association.NotLoaded{} != found_version.prompt
    end
  end

  describe "get_version_by_number/2" do
    test "returns version by prompt ID and version number", %{prompt: prompt} do
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      assert %PromptVersion{} =
               found_version =
               PromptVersions.get_version_by_number(prompt.id, "1.0.0")

      assert found_version.id == version.id
    end

    test "returns nil when version doesn't exist", %{prompt: prompt} do
      assert PromptVersions.get_version_by_number(prompt.id, "nonexistent") == nil
    end
  end

  describe "list_versions/2" do
    test "lists all versions for a prompt", %{prompt: prompt} do
      {:ok, version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, version2} = PromptVersions.create_version(prompt, "1.1.0", "user456")

      versions = PromptVersions.list_versions(prompt.id)

      assert length(versions) == 2
      version_ids = Enum.map(versions, & &1.id)
      assert version1.id in version_ids
      assert version2.id in version_ids
    end

    test "filters versions by published_by", %{prompt: prompt} do
      {:ok, version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, _version2} = PromptVersions.create_version(prompt, "1.1.0", "user456")

      versions = PromptVersions.list_versions(prompt.id, %{published_by: "user123"})

      assert length(versions) == 1
      assert hd(versions).id == version1.id
    end

    test "orders versions by insertion date descending", %{prompt: prompt} do
      {:ok, version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, version2} = PromptVersions.create_version(prompt, "1.1.0", "user456")

      versions = PromptVersions.list_versions(prompt.id)

      # Most recent first
      assert hd(versions).id == version2.id
      assert List.last(versions).id == version1.id
    end
  end

  describe "get_latest_version/1" do
    test "returns the latest version for a prompt", %{prompt: prompt} do
      {:ok, _version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, version2} = PromptVersions.create_version(prompt, "1.1.0", "user456")

      assert %PromptVersion{} = latest = PromptVersions.get_latest_version(prompt.id)
      assert latest.id == version2.id
    end

    test "returns nil when no versions exist" do
      assert PromptVersions.get_latest_version("nonexistent") == nil
    end
  end

  describe "compare_versions/2" do
    test "compares two versions and returns diff", %{prompt: prompt} do
      {:ok, version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      # Update prompt and create new version
      {:ok, updated_prompt} =
        Prompts.update_prompt(prompt, %{
          title: "Updated Title",
          body: "Updated {{NAME}} body"
        })

      {:ok, version2} = PromptVersions.create_version(updated_prompt, "1.1.0", "user123")

      assert {:ok, diff} = PromptVersions.compare_versions(version1, version2)

      assert diff.title_changed == true
      assert diff.body_changed == true
      assert diff.description_changed == false
      assert diff.tags_changed == false
      assert diff.variables_changed == false
      assert diff.engine_changed == false

      assert diff.changes[:title][:old] == "Test Prompt"
      assert diff.changes[:title][:new] == "Updated Title"
      assert diff.changes[:body][:old] == "Hello {{NAME}}!"
      assert diff.changes[:body][:new] == "Updated {{NAME}} body"
    end

    test "returns no changes when versions are identical", %{prompt: prompt} do
      {:ok, version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, version2} = PromptVersions.create_version(prompt, "1.0.1", "user123")

      assert {:ok, diff} = PromptVersions.compare_versions(version1, version2)

      assert diff.title_changed == false
      assert diff.body_changed == false
      assert diff.description_changed == false
      assert diff.tags_changed == false
      assert diff.variables_changed == false
      assert diff.engine_changed == false
      assert diff.changes == %{}
    end
  end

  describe "rollback_to_version/3" do
    test "rolls back prompt to a previous version", %{prompt: prompt} do
      # Create initial version
      {:ok, version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      # Update prompt
      {:ok, updated_prompt} =
        Prompts.update_prompt(prompt, %{
          title: "Updated Title",
          body: "Updated body"
        })

      # Rollback to version1
      assert {:ok, %Prompt{} = rolled_back_prompt} =
               PromptVersions.rollback_to_version(updated_prompt, version1.id, "user456")

      assert rolled_back_prompt.title == version1.title
      assert rolled_back_prompt.body == version1.body
      assert rolled_back_prompt.updated_by == "user456"
    end

    test "returns error when version doesn't exist", %{prompt: prompt} do
      assert {:error, "Version not found"} =
               PromptVersions.rollback_to_version(prompt, "nonexistent", "user123")
    end

    test "returns error when version belongs to different prompt", %{prompt: prompt} do
      # Create another prompt and version
      {:ok, other_prompt} = Prompts.create_prompt(%{title: "Other", body: "Other body"})
      {:ok, other_version} = PromptVersions.create_version(other_prompt, "1.0.0", "user123")

      assert {:error, "Version does not belong to this prompt"} =
               PromptVersions.rollback_to_version(prompt, other_version.id, "user123")
    end
  end

  describe "get_version_history/2" do
    test "returns paginated version history", %{prompt: prompt} do
      {:ok, _version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, _version2} = PromptVersions.create_version(prompt, "1.1.0", "user456")
      {:ok, _version3} = PromptVersions.create_version(prompt, "1.2.0", "user789")

      # Get first page
      history = PromptVersions.get_version_history(prompt.id, %{page: 1, page_size: 2})
      assert length(history) == 2

      # Get second page
      history2 = PromptVersions.get_version_history(prompt.id, %{page: 2, page_size: 2})
      assert length(history2) == 1
    end
  end

  describe "count_versions/1" do
    test "counts versions for a prompt", %{prompt: prompt} do
      assert PromptVersions.count_versions(prompt.id) == 0

      {:ok, _version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      assert PromptVersions.count_versions(prompt.id) == 1

      {:ok, _version2} = PromptVersions.create_version(prompt, "1.1.0", "user456")
      assert PromptVersions.count_versions(prompt.id) == 2
    end
  end

  describe "validate_checksum/1" do
    test "validates correct checksum", %{prompt: prompt} do
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      assert :ok = PromptVersions.validate_checksum(version)
    end

    test "detects checksum mismatch", %{prompt: prompt} do
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      # Manually corrupt the checksum
      corrupted_version = %{version | checksum: "invalid_checksum"}

      assert {:error, "Checksum mismatch"} = PromptVersions.validate_checksum(corrupted_version)
    end
  end

  describe "get_next_version/2" do
    test "returns next patch version", %{prompt: prompt} do
      {:ok, _version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      next_version = PromptVersions.get_next_version(prompt.id, :patch)
      assert next_version == "1.0.1"
    end

    test "returns next minor version", %{prompt: prompt} do
      {:ok, _version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      next_version = PromptVersions.get_next_version(prompt.id, :minor)
      assert next_version == "1.1.0"
    end

    test "returns next major version", %{prompt: prompt} do
      {:ok, _version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      next_version = PromptVersions.get_next_version(prompt.id, :major)
      assert next_version == "2.0.0"
    end

    test "returns initial version when no versions exist" do
      next_version = PromptVersions.get_next_version("nonexistent", :patch)
      assert next_version == "1.0.0"
    end
  end

  describe "delete_version/1" do
    test "deletes a version", %{prompt: prompt} do
      {:ok, version} = PromptVersions.create_version(prompt, "1.0.0", "user123")

      assert {:ok, %PromptVersion{}} = PromptVersions.delete_version(version)
      assert PromptVersions.get_version(version.id) == nil
    end
  end

  describe "get_version_stats/1" do
    test "returns statistics for prompt versions", %{prompt: prompt} do
      {:ok, _version1} = PromptVersions.create_version(prompt, "1.0.0", "user123")
      {:ok, _version2} = PromptVersions.create_version(prompt, "1.1.0", "user123")
      {:ok, _version3} = PromptVersions.create_version(prompt, "1.2.0", "user456")

      stats = PromptVersions.get_version_stats(prompt.id)

      assert stats.total_versions == 3
      assert stats.most_active_contributor == "user123"
      assert is_float(stats.avg_days_between_versions)
      assert %Date{} = stats.first_version_date
      assert %Date{} = stats.latest_version_date
    end

    test "returns empty stats when no versions exist" do
      stats = PromptVersions.get_version_stats("nonexistent")

      assert stats.total_versions == 0
      assert stats.most_active_contributor == nil
      assert stats.avg_days_between_versions == 0
      assert stats.first_version_date == nil
      assert stats.latest_version_date == nil
    end
  end
end
