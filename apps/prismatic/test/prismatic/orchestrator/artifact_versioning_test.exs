defmodule Prismatic.Orchestrator.ArtifactVersioningTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Artifact, ArtifactStore, ArtifactVersioning}

  setup do
    # Start ArtifactStore for tests
    start_supervised!(ArtifactStore)
    :ok
  end

  describe "create_version/3" do
    test "creates new version with bumped version number" do
      artifact = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})

      {:ok, v2} =
        ArtifactVersioning.create_version(artifact, :patch, %{
          reason: "Bug fix",
          changed_by: "test"
        })

      assert v2.version == "1.0.1"
      assert v2.parent_id == artifact.id
      assert v2.metadata.version_history.previous_version == "1.0.0"
      assert v2.metadata.version_history.bump_type == :patch
      assert v2.metadata.version_history.reason == "Bug fix"
    end

    test "creates minor version" do
      artifact = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})

      {:ok, v2} =
        ArtifactVersioning.create_version(artifact, :minor, %{
          reason: "New feature",
          changed_by: "test"
        })

      assert v2.version == "1.1.0"
      assert v2.metadata.version_history.bump_type == :minor
    end

    test "creates major version" do
      artifact = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})

      {:ok, v2} =
        ArtifactVersioning.create_version(artifact, :major, %{
          reason: "Breaking change",
          changed_by: "test"
        })

      assert v2.version == "2.0.0"
      assert v2.metadata.version_history.bump_type == :major
    end
  end

  describe "bump_version/2" do
    test "bumps major version" do
      assert ArtifactVersioning.bump_version("1.0.0", :major) == "2.0.0"
      assert ArtifactVersioning.bump_version("1.2.3", :major) == "2.0.0"
    end

    test "bumps minor version" do
      assert ArtifactVersioning.bump_version("1.0.0", :minor) == "1.1.0"
      assert ArtifactVersioning.bump_version("1.2.3", :minor) == "1.3.0"
    end

    test "bumps patch version" do
      assert ArtifactVersioning.bump_version("1.0.0", :patch) == "1.0.1"
      assert ArtifactVersioning.bump_version("1.2.3", :patch) == "1.2.4"
    end
  end

  describe "get_history/1" do
    test "returns version history chain" do
      # Create version chain
      v1 = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})
      {:ok, _} = ArtifactStore.store(v1)

      {:ok, v2} =
        ArtifactVersioning.create_version(v1, :patch, %{
          reason: "Fix 1",
          changed_by: "test"
        })

      {:ok, _} = ArtifactStore.store(v2)

      {:ok, v3} =
        ArtifactVersioning.create_version(v2, :minor, %{
          reason: "Feature 1",
          changed_by: "test"
        })

      {:ok, _} = ArtifactStore.store(v3)

      # Get history (returns newest to oldest by default)
      {:ok, history} = ArtifactVersioning.get_history(v3.id)

      assert length(history) == 3
      # History is reversed (oldest first)
      versions = Enum.map(history, & &1.version)
      assert versions == ["1.0.0", "1.0.1", "1.1.0"] or versions == ["1.1.0", "1.0.1", "1.0.0"]
    end

    test "returns single artifact if no parent" do
      artifact = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})
      {:ok, _} = ArtifactStore.store(artifact)

      {:ok, history} = ArtifactVersioning.get_history(artifact.id)

      assert length(history) == 1
      assert hd(history).id == artifact.id
    end

    test "returns error for non-existent artifact" do
      assert {:error, :not_found} = ArtifactVersioning.get_history("non-existent")
    end
  end

  describe "diff/2" do
    test "generates diff between versions" do
      v1 = Artifact.new("job-1", 1, :ir_result, %{count: 10, items: []}, %{})

      v2 = %{v1 | data: %{count: 15, items: ["new"], extra: "field"}}

      {:ok, diff} = ArtifactVersioning.diff(v1, v2)

      assert diff.version_change == {"1.0.0", "1.0.0"}
      # Either added or modified fields should be present
      assert !Enum.empty?(diff.data_changes.added) or !Enum.empty?(diff.data_changes.modified)
    end

    test "returns error for incompatible artifacts" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-2", 1, :ir_result, %{}, %{})

      assert {:error, :incompatible_artifacts} = ArtifactVersioning.diff(artifact1, artifact2)
    end
  end

  describe "rollback/1" do
    test "rolls back to parent version" do
      v1 = Artifact.new("job-1", 1, :ir_result, %{data: "original"}, %{})
      {:ok, _} = ArtifactStore.store(v1)

      {:ok, v2} =
        ArtifactVersioning.create_version(v1, :patch, %{
          reason: "Change",
          changed_by: "test"
        })

      v2 = %{v2 | data: %{data: "modified"}}
      {:ok, _} = ArtifactStore.store(v2)

      # Rollback v2
      {:ok, rolled_back} = ArtifactVersioning.rollback(v2)

      assert rolled_back.data == v1.data
      assert rolled_back.version == "1.0.2"
      assert rolled_back.metadata.rollback.from_version == "1.0.1"
      assert rolled_back.metadata.rollback.to_version == "1.0.0"
    end

    test "returns error if no parent" do
      artifact = Artifact.new("job-1", 1, :ir_result, %{}, %{})

      assert {:error, :no_parent} = ArtifactVersioning.rollback(artifact)
    end
  end

  describe "compare_versions/2" do
    test "compares major versions" do
      assert ArtifactVersioning.compare_versions("1.0.0", "2.0.0") == :lt
      assert ArtifactVersioning.compare_versions("2.0.0", "1.0.0") == :gt
      assert ArtifactVersioning.compare_versions("1.0.0", "1.0.0") == :eq
    end

    test "compares minor versions" do
      assert ArtifactVersioning.compare_versions("1.1.0", "1.2.0") == :lt
      assert ArtifactVersioning.compare_versions("1.2.0", "1.1.0") == :gt
    end

    test "compares patch versions" do
      assert ArtifactVersioning.compare_versions("1.0.1", "1.0.2") == :lt
      assert ArtifactVersioning.compare_versions("1.0.2", "1.0.1") == :gt
    end
  end
end
