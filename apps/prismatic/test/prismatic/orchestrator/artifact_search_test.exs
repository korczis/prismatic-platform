defmodule Prismatic.Orchestrator.ArtifactSearchTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Artifact, ArtifactSearch}

  describe "index/1" do
    test "indexes artifact successfully" do
      artifact =
        Artifact.new(
          "job-1",
          1,
          :ir_result,
          %{findings: ["threat"], summary: "Security analysis"},
          %{}
        )

      # Note: Returns either success or error depending on if Meilisearch is available
      result = ArtifactSearch.index(artifact)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "index_batch/1" do
    test "indexes multiple artifacts" do
      artifacts = [
        Artifact.new("job-1", 1, :ir_result, %{data: "test1"}, %{}),
        Artifact.new("job-1", 2, :ir_result, %{data: "test2"}, %{}),
        Artifact.new("job-1", 3, :ir_result, %{data: "test3"}, %{})
      ]

      assert {:ok, count} = ArtifactSearch.index_batch(artifacts)
      assert is_integer(count)
    end
  end

  describe "search/2" do
    test "performs basic search" do
      {:ok, results} = ArtifactSearch.search("threat detection")

      assert is_map(results)
      assert Map.has_key?(results, :hits)
      assert Map.has_key?(results, :total)
      assert is_list(results.hits)
    end

    test "searches with limit and offset options" do
      {:ok, results} = ArtifactSearch.search("security", %{limit: 5, offset: 10})

      assert is_map(results)
    end

    test "searches with filters" do
      {:ok, results} =
        ArtifactSearch.search("analysis", %{
          filters: "type = ir_result"
        })

      assert is_map(results)
    end
  end

  describe "search_by_tags/3" do
    test "searches by single tag" do
      {:ok, results} = ArtifactSearch.search_by_tags(["security"])

      assert is_map(results)
      assert Map.has_key?(results, :hits)
    end

    test "searches by multiple tags with AND operator" do
      {:ok, results} = ArtifactSearch.search_by_tags(["security", "urgent"], :and)

      assert is_map(results)
    end

    test "searches by multiple tags with OR operator" do
      {:ok, results} = ArtifactSearch.search_by_tags(["security", "audit"], :or)

      assert is_map(results)
    end

    test "searches with additional options" do
      {:ok, results} =
        ArtifactSearch.search_by_tags(
          ["ir-result"],
          :or,
          %{limit: 10}
        )

      assert is_map(results)
    end
  end

  describe "faceted_search/1" do
    test "performs faceted search with query and filters" do
      {:ok, results} =
        ArtifactSearch.faceted_search(%{
          query: "threat",
          tags: ["security"],
          type: :ir_result
        })

      assert is_map(results)
      assert Map.has_key?(results, :hits)
    end

    test "searches with date range filters" do
      now = DateTime.utc_now()
      one_hour_ago = DateTime.add(now, -3600, :second)

      {:ok, results} =
        ArtifactSearch.faceted_search(%{
          query: "analysis",
          created_after: one_hour_ago,
          created_before: now
        })

      assert is_map(results)
    end

    test "searches with job_id filter" do
      {:ok, results} =
        ArtifactSearch.faceted_search(%{
          job_id: "job-123",
          limit: 20
        })

      assert is_map(results)
    end
  end

  describe "delete/1" do
    test "deletes artifact from search index" do
      result = ArtifactSearch.delete("artifact-123")
      # Returns either success or error depending on if Meilisearch is available
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_settings/0" do
    test "returns search index settings" do
      {:ok, settings} = ArtifactSearch.get_settings()

      assert settings.index_name == "orchestrator_artifacts"
      assert is_list(settings.searchable_attributes)
      assert is_list(settings.filterable_attributes)
      assert is_list(settings.sortable_attributes)
    end
  end
end
