defmodule Sparkline.AnalysisFixtures do
  @moduledoc """
  This module defines test helpers for creating analysis entities.
  """

  alias Sparkline.{Repo, Analysis}
  import Sparkline.AuthFixtures

  @doc """
  Generate a completed analysis for testing.
  """
  def analysis_fixture(attrs \\ %{}) do
    workspace_id =
      attrs[:workspace_id] ||
        Sparkline.WorkspaceFixtures.workspace_fixture(user_fixture()).id

    defaults = %{
      workspace_id: workspace_id,
      input_type: "text",
      input_content: "Sample analysis content for testing",
      input_metadata: %{"platform" => "x"},
      analysis_type: "core",
      status: "completed",
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now(),
      processing_time_ms: 1500,
      confidence_score: 0.85,
      result_summary: "Test analysis result",
      result_data: %{
        "decision" => "post_immediately",
        "score" => 0.87,
        "epistemic_status" => "high_confidence"
      }
    }

    attrs_with_defaults = Map.merge(defaults, Enum.into(attrs, %{}))

    {:ok, analysis} =
      %Analysis.Analysis{}
      |> Analysis.Analysis.changeset(attrs_with_defaults)
      |> Repo.insert()

    analysis
  end

  @doc """
  Generate multiple analyses for testing pagination and ordering.
  """
  def analysis_list_fixture(count, workspace_id, base_attrs \\ %{}) do
    for i <- 1..count do
      attrs =
        Map.merge(base_attrs, %{
          workspace_id: workspace_id,
          input_content: "Analysis #{i}",
          # Stagger timestamps to test ordering
          inserted_at: DateTime.utc_now() |> DateTime.add(i * 10, :second)
        })

      analysis_fixture(attrs)
    end
  end

  @doc """
  Generate analysis with specific status for testing filtering.
  """
  def analysis_with_status_fixture(status, attrs \\ %{}) do
    analysis_fixture(Map.put(attrs, :status, status))
  end

  @doc """
  Generate archived analysis for testing soft delete.
  """
  def archived_analysis_fixture(attrs \\ %{}) do
    analysis_fixture(Map.put(attrs, :archived_at, DateTime.utc_now()))
  end
end
