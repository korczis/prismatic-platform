defmodule PrismaticNarrative.ProjectorTest do
  use ExUnit.Case, async: true

  alias PrismaticNarrative.Projector

  describe "project/3" do
    test "projects narrative with relative timeline in days" do
      narrative = build_valid_narrative()
      timeline = {:relative, {7, :days}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert is_binary(projection.id)
      assert String.starts_with?(projection.id, "proj_")
      assert projection.source_narrative_id == narrative.id
      assert %DateTime{} = projection.projected_at
      assert projection.timeline == timeline
      assert is_list(projection.trajectories)
      assert length(projection.trajectories) > 0
      assert is_float(projection.stability)
      assert projection.stability >= 0.0
      assert projection.stability <= 1.0
      assert is_list(projection.divergence_points)
      assert is_map(projection.metadata)
    end

    test "projects narrative with relative timeline in hours" do
      narrative = build_valid_narrative()
      timeline = {:relative, {24, :hours}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert length(projection.trajectories) > 0
    end

    test "projects narrative with relative timeline in minutes" do
      narrative = build_valid_narrative()
      timeline = {:relative, {60, :minutes}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert length(projection.trajectories) > 0
    end

    test "projects narrative with relative timeline in weeks" do
      narrative = build_valid_narrative()
      timeline = {:relative, {4, :weeks}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert length(projection.trajectories) > 0
    end

    test "projects narrative with relative timeline in months" do
      narrative = build_valid_narrative()
      timeline = {:relative, {3, :months}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert length(projection.trajectories) > 0
    end

    test "projects narrative with absolute timeline in the future" do
      narrative = build_valid_narrative()
      future = DateTime.add(DateTime.utc_now(), 7 * 86_400, :second)
      timeline = {:absolute, future}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert length(projection.trajectories) > 0
    end

    test "returns error for absolute timeline in the past" do
      narrative = build_valid_narrative()
      past = DateTime.add(DateTime.utc_now(), -86_400, :second)
      timeline = {:absolute, past}

      assert {:error, :target_in_past} = Projector.project(narrative, timeline)
    end

    test "projects narrative with until_divergence timeline" do
      narrative = build_valid_narrative()
      timeline = {:until_divergence, 0.5}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      assert length(projection.trajectories) > 0
    end

    test "returns error for invalid timeline format" do
      narrative = build_valid_narrative()

      assert {:error, :invalid_timeline} = Projector.project(narrative, :bad_timeline)
      assert {:error, :invalid_timeline} = Projector.project(narrative, "not a tuple")
    end

    test "returns error for non-map narrative" do
      assert {:error, :invalid_narrative} =
               Projector.project("not a map", {:relative, {1, :days}})

      assert {:error, :invalid_narrative} =
               Projector.project(nil, {:relative, {1, :days}})

      assert {:error, :invalid_narrative} =
               Projector.project(42, {:relative, {1, :days}})
    end

    test "returns error for narrative without primary_line" do
      bad_narrative = %{id: "no_primary", alternatives: []}

      assert {:error, :missing_primary_line} =
               Projector.project(bad_narrative, {:relative, {1, :days}})
    end

    test "returns error for narrative with empty primary_line" do
      bad_narrative = %{id: "empty_primary", primary_line: [], alternatives: []}

      assert {:error, :empty_primary_line} =
               Projector.project(bad_narrative, {:relative, {1, :days}})
    end

    test "trajectory elements have expected structure" do
      narrative = build_valid_narrative()
      timeline = {:relative, {3, :days}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      trajectory = List.first(projection.trajectories)

      assert is_binary(trajectory.id)
      assert is_list(trajectory.elements)
      assert is_float(trajectory.probability) or is_integer(trajectory.probability)
      assert is_list(trajectory.stability_curve)

      for element <- trajectory.elements do
        assert is_binary(element.id)
        assert element.type == :projected
        assert is_map(element.content)
        assert is_float(element.confidence)
        assert element.confidence >= 0.0
        assert element.confidence <= 1.0
      end
    end

    test "confidence decays over projection steps" do
      narrative = build_valid_narrative()
      timeline = {:relative, {30, :days}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      trajectory = List.first(projection.trajectories)

      confidences = Enum.map(trajectory.elements, & &1.confidence)

      # Confidence should generally decay (not strictly monotonic due to rounding,
      # but the last should be lower than the first)
      assert List.first(confidences) >= List.last(confidences)
    end

    test "custom confidence decay rate affects projection" do
      narrative = build_valid_narrative()
      timeline = {:relative, {10, :days}}

      assert {:ok, fast_decay} =
               Projector.project(narrative, timeline, confidence_decay: 0.8)

      assert {:ok, slow_decay} =
               Projector.project(narrative, timeline, confidence_decay: 0.99)

      fast_trajectory = List.first(fast_decay.trajectories)
      slow_trajectory = List.first(slow_decay.trajectories)

      fast_last = List.last(fast_trajectory.elements).confidence
      slow_last = List.last(slow_trajectory.elements).confidence

      # Slower decay should preserve more confidence
      assert slow_last >= fast_last
    end

    test "generates trajectories when narrative has alternatives with branching enabled" do
      narrative = build_narrative_with_alternatives()
      timeline = {:relative, {7, :days}}

      assert {:ok, projection} =
               Projector.project(narrative, timeline,
                 branch_on_divergence: true,
                 max_branches: 3,
                 stability_threshold: 0.0
               )

      # With stability_threshold: 0.0, all trajectories are kept
      assert length(projection.trajectories) >= 1
    end

    test "branch_on_divergence false produces single trajectory" do
      narrative = build_narrative_with_alternatives()
      timeline = {:relative, {7, :days}}

      assert {:ok, projection} =
               Projector.project(narrative, timeline, branch_on_divergence: false)

      assert length(projection.trajectories) == 1
    end

    test "metadata tracks projection configuration" do
      narrative = build_valid_narrative()
      timeline = {:relative, {5, :days}}
      opts = [confidence_decay: 0.9, stability_threshold: 0.4]

      assert {:ok, projection} = Projector.project(narrative, timeline, opts)
      assert is_map(projection.metadata)
      assert Map.has_key?(projection.metadata, :step_count)
      assert Map.has_key?(projection.metadata, :trajectory_count)
      assert projection.metadata.step_count > 0
    end

    test "stability curve entries are datetime-float tuples" do
      narrative = build_valid_narrative()
      timeline = {:relative, {3, :days}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      trajectory = List.first(projection.trajectories)

      for {dt, stability} <- trajectory.stability_curve do
        assert %DateTime{} = dt
        assert is_float(stability)
      end
    end
  end

  describe "stability_at/2" do
    test "returns stability at a given datetime from projection" do
      narrative = build_valid_narrative()
      timeline = {:relative, {7, :days}}

      assert {:ok, projection} = Projector.project(narrative, timeline)
      target_time = DateTime.add(DateTime.utc_now(), 3 * 86_400, :second)

      assert {:ok, stability} = Projector.stability_at(projection, target_time)
      assert is_float(stability)
      assert stability >= 0.0
    end

    test "returns error for empty projection" do
      empty_projection = %{trajectories: []}

      assert {:error, :no_stability_data} =
               Projector.stability_at(empty_projection, DateTime.utc_now())
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_projection} =
               Projector.stability_at("not a projection", DateTime.utc_now())
    end
  end

  describe "most_likely/1" do
    test "returns the highest probability trajectory" do
      narrative = build_narrative_with_alternatives()
      timeline = {:relative, {7, :days}}

      assert {:ok, projection} =
               Projector.project(narrative, timeline, stability_threshold: 0.0)

      assert {:ok, trajectory} = Projector.most_likely(projection)
      assert is_binary(trajectory.id)
      assert trajectory.probability > 0
    end

    test "returns error for projection with no trajectories" do
      empty_projection = %{trajectories: []}

      assert {:error, :no_trajectories} = Projector.most_likely(empty_projection)
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_projection} = Projector.most_likely("not a map")
      assert {:error, :invalid_projection} = Projector.most_likely(nil)
    end
  end

  describe "has_divergence?/2" do
    test "returns true when divergence exceeds threshold" do
      projection_with_divergence = %{
        divergence_points: [
          %{at: DateTime.utc_now(), trajectories: ["t1", "t2"], cause: :test, magnitude: 0.5}
        ]
      }

      assert Projector.has_divergence?(projection_with_divergence, 0.3)
    end

    test "returns false when divergence below threshold" do
      projection_with_divergence = %{
        divergence_points: [
          %{at: DateTime.utc_now(), trajectories: ["t1", "t2"], cause: :test, magnitude: 0.1}
        ]
      }

      refute Projector.has_divergence?(projection_with_divergence, 0.3)
    end

    test "returns false for projection with no divergence points" do
      projection = %{divergence_points: []}

      refute Projector.has_divergence?(projection, 0.1)
    end

    test "returns false for non-map input" do
      refute Projector.has_divergence?("not a map", 0.5)
      refute Projector.has_divergence?(nil, 0.5)
    end

    test "returns false for projection without divergence_points key" do
      refute Projector.has_divergence?(%{}, 0.5)
    end
  end

  # Helpers

  defp build_valid_narrative do
    now = DateTime.utc_now()

    %{
      id: "test_nar_proj_001",
      composed_at: now,
      source_type: :bifurcation,
      primary_line: [
        %{
          id: "e1",
          type: :observation,
          content: "Observed pattern in dataset",
          confidence: 0.85,
          source_ref: "detector_1",
          temporal_marker: now
        }
      ],
      alternatives: [],
      coherence_score: 0.9,
      temporal_bounds: %{earliest: now, latest: now, scope: :all},
      metadata: %{}
    }
  end

  defp build_narrative_with_alternatives do
    now = DateTime.utc_now()

    %{
      id: "test_nar_proj_alt",
      composed_at: now,
      source_type: :bifurcation,
      primary_line: [
        %{
          id: "e1",
          type: :observation,
          content: "Primary observation",
          confidence: 0.9,
          source_ref: "detector_1",
          temporal_marker: now
        }
      ],
      alternatives: [
        %{
          id: "alt_1",
          composed_at: now,
          source_type: :alternative,
          primary_line: [
            %{
              id: "e_alt1",
              type: :observation,
              content: "Alternative observation",
              confidence: 0.6,
              source_ref: "detector_2",
              temporal_marker: now
            }
          ],
          alternatives: [],
          coherence_score: 0.7,
          temporal_bounds: %{earliest: now, latest: now, scope: :all},
          metadata: %{alternative: true}
        },
        %{
          id: "alt_2",
          composed_at: now,
          source_type: :alternative,
          primary_line: [
            %{
              id: "e_alt2",
              type: :hypothesis,
              content: "Second alternative",
              confidence: 0.4,
              source_ref: "detector_3",
              temporal_marker: now
            }
          ],
          alternatives: [],
          coherence_score: 0.5,
          temporal_bounds: %{earliest: now, latest: now, scope: :all},
          metadata: %{alternative: true}
        }
      ],
      coherence_score: 0.85,
      temporal_bounds: %{earliest: now, latest: now, scope: :all},
      metadata: %{}
    }
  end
end
