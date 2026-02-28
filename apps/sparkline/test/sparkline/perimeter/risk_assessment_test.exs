defmodule Sparkline.Perimeter.RiskAssessmentTest do
  use Sparkline.DataCase, async: true

  alias Sparkline.Perimeter.RiskAssessment
  alias Sparkline.Workspace

  setup do
    workspace = insert(:workspace)
    {:ok, workspace: workspace}
  end

  describe "changeset/2" do
    test "valid changeset with all required fields", %{workspace: workspace} do
      attrs = %{
        workspace_id: workspace.id,
        domain: "example.com",
        assessed_at: DateTime.utc_now(),
        score: 0.35,
        level: "medium",
        grade: "C",
        numeric_grade: 600
      }

      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert changeset.valid?
    end

    test "invalid without required fields" do
      changeset = RiskAssessment.changeset(%RiskAssessment{}, %{})
      refute changeset.valid?

      assert "can't be blank" in errors_on(changeset).workspace_id
      assert "can't be blank" in errors_on(changeset).domain
      assert "can't be blank" in errors_on(changeset).assessed_at
    end

    test "validates score range" do
      attrs = %{score: 1.5}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "must be less than or equal to 1.0" in errors_on(changeset).score

      attrs = %{score: -0.1}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "must be greater than or equal to 0.0" in errors_on(changeset).score
    end

    test "validates numeric grade range" do
      attrs = %{numeric_grade: 950}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "must be less than or equal to 900" in errors_on(changeset).numeric_grade

      attrs = %{numeric_grade: 250}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "must be greater than or equal to 300" in errors_on(changeset).numeric_grade
    end

    test "validates level values" do
      attrs = %{level: "invalid"}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "is invalid" in errors_on(changeset).level
    end

    test "validates grade values" do
      attrs = %{grade: "Z"}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "is invalid" in errors_on(changeset).grade
    end

    test "validates trend values" do
      attrs = %{trend: "unknown"}
      changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
      assert "is invalid" in errors_on(changeset).trend
    end

    test "validates domain format" do
      invalid_domains = ["", "a", ".example.com", "example.com.", "example"]

      for domain <- invalid_domains do
        attrs = %{domain: domain}
        changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
        refute changeset.valid?, "Expected #{domain} to be invalid"
      end

      valid_domains = ["example.com", "sub.example.com", "example.co.uk"]

      for domain <- valid_domains do
        attrs = %{
          workspace_id: Ecto.UUID.generate(),
          domain: domain,
          assessed_at: DateTime.utc_now(),
          score: 0.5,
          level: "medium",
          grade: "C",
          numeric_grade: 600
        }

        changeset = RiskAssessment.changeset(%RiskAssessment{}, attrs)
        assert changeset.valid?, "Expected #{domain} to be valid"
      end
    end
  end

  describe "get_latest/2" do
    test "returns latest assessment for domain", %{workspace: workspace} do
      domain = "example.com"

      # Create multiple assessments
      {:ok, _old} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.add(DateTime.utc_now(), -3600, :second),
          score: 0.4,
          level: "medium",
          grade: "C",
          numeric_grade: 600
        })

      {:ok, latest} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.utc_now(),
          score: 0.3,
          level: "low",
          grade: "B",
          numeric_grade: 750
        })

      {:ok, result} = RiskAssessment.get_latest(workspace.id, domain)
      assert result.id == latest.id
      assert result.grade == "B"
    end

    test "returns error when no assessment exists", %{workspace: workspace} do
      assert {:error, :not_found} = RiskAssessment.get_latest(workspace.id, "unknown.com")
    end
  end

  describe "get_history/3" do
    test "returns assessment history in descending order", %{workspace: workspace} do
      domain = "example.com"

      # Create assessments
      assessments =
        for i <- 1..5 do
          {:ok, assessment} =
            RiskAssessment.create(%{
              workspace_id: workspace.id,
              domain: domain,
              assessed_at: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
              score: 0.3 + i * 0.1,
              level: "medium",
              grade: "C",
              numeric_grade: 600
            })

          assessment
        end

      history = RiskAssessment.get_history(workspace.id, domain)

      assert length(history) == 5
      # Should be in descending order by assessed_at
      # Most recent (i=1)
      assert hd(history).score == 0.4
    end

    test "respects limit option", %{workspace: workspace} do
      domain = "example.com"

      # Create 10 assessments
      for i <- 1..10 do
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
          score: 0.3,
          level: "medium",
          grade: "C",
          numeric_grade: 600
        })
      end

      history = RiskAssessment.get_history(workspace.id, domain, limit: 3)
      assert length(history) == 3
    end

    test "respects since option", %{workspace: workspace} do
      domain = "example.com"
      cutoff = DateTime.add(DateTime.utc_now(), -2 * 3600, :second)

      # Create old assessment
      {:ok, _old} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.add(DateTime.utc_now(), -3 * 3600, :second),
          score: 0.5,
          level: "medium",
          grade: "C",
          numeric_grade: 600
        })

      # Create recent assessment
      {:ok, recent} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.add(DateTime.utc_now(), -1 * 3600, :second),
          score: 0.3,
          level: "low",
          grade: "B",
          numeric_grade: 750
        })

      history = RiskAssessment.get_history(workspace.id, domain, since: cutoff)
      assert length(history) == 1
      assert hd(history).id == recent.id
    end
  end

  describe "get_cached/2" do
    test "returns cached assessment when not expired", %{workspace: workspace} do
      domain = "example.com"

      {:ok, assessment} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.utc_now(),
          score: 0.3,
          level: "low",
          grade: "B",
          numeric_grade: 750,
          # 15 minutes
          cached_until: DateTime.add(DateTime.utc_now(), 900, :second)
        })

      {:ok, result} = RiskAssessment.get_cached(workspace.id, domain)
      assert result.id == assessment.id
    end

    test "returns error when cache expired", %{workspace: workspace} do
      domain = "example.com"

      {:ok, _assessment} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.utc_now(),
          score: 0.3,
          level: "low",
          grade: "B",
          numeric_grade: 750,
          # Expired
          cached_until: DateTime.add(DateTime.utc_now(), -1, :second)
        })

      assert {:error, :not_found} = RiskAssessment.get_cached(workspace.id, domain)
    end
  end

  describe "get_stats/1" do
    test "returns aggregated statistics", %{workspace: workspace} do
      # Create assessments with different grades
      grades = ["A", "A", "B", "B", "B", "C", "D"]
      levels = ["minimal", "minimal", "low", "low", "low", "medium", "high"]
      scores = [0.05, 0.08, 0.15, 0.20, 0.25, 0.45, 0.65]

      for {grade, level, score} <- Enum.zip([grades, levels, scores]) do
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: "test#{grade}.com",
          assessed_at: DateTime.utc_now(),
          score: score,
          level: level,
          grade: grade,
          numeric_grade: 600
        })
      end

      stats = RiskAssessment.get_stats(workspace.id)

      assert stats.total_assessments == 7
      assert stats.by_grade["A"] == 2
      assert stats.by_grade["B"] == 3
      assert stats.by_grade["C"] == 1
      assert stats.by_grade["D"] == 1
      assert stats.by_level["low"] == 3
      assert stats.average_score > 0
    end

    test "returns zero stats for empty workspace", %{workspace: workspace} do
      stats = RiskAssessment.get_stats(workspace.id)

      assert stats.total_assessments == 0
      assert stats.by_grade == %{}
      assert stats.by_level == %{}
      assert stats.average_score == 0.0
    end
  end

  describe "prune_old/2" do
    test "deletes assessments older than retention period", %{workspace: workspace} do
      domain = "example.com"

      # Create old assessment (100 days ago)
      {:ok, old} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.add(DateTime.utc_now(), -100 * 24 * 60 * 60, :second),
          score: 0.5,
          level: "medium",
          grade: "C",
          numeric_grade: 600
        })

      # Create recent assessment (10 days ago)
      {:ok, recent} =
        RiskAssessment.create(%{
          workspace_id: workspace.id,
          domain: domain,
          assessed_at: DateTime.add(DateTime.utc_now(), -10 * 24 * 60 * 60, :second),
          score: 0.3,
          level: "low",
          grade: "B",
          numeric_grade: 750
        })

      # Prune assessments older than 90 days
      {deleted_count, _} = RiskAssessment.prune_old(workspace.id, 90)

      assert deleted_count == 1

      # Old should be deleted
      assert Repo.get(RiskAssessment, old.id) == nil
      # Recent should still exist
      assert Repo.get(RiskAssessment, recent.id) != nil
    end
  end
end
