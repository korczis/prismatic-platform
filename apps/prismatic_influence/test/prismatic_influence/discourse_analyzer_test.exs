defmodule PrismaticInfluence.DiscourseAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence.DiscourseAnalyzer

  @valid_data %{source: :social_media, samples: [%{content: "a"}, %{content: "b"}]}
  @valid_options %{timeframe: :last_30_days, sensitivity: :medium}

  describe "detect_shifts/2" do
    test "returns ok tuple with list of shifts" do
      assert {:ok, shifts} = DiscourseAnalyzer.detect_shifts(@valid_data, @valid_options)
      assert is_list(shifts)
    end

    test "each shift has required keys" do
      samples =
        Enum.map(1..20, fn i ->
          %{
            content: "sample #{i}",
            position: Enum.random([:radical, :acceptable, :sensible]),
            frame: Enum.random([:economic, :moral, :security]),
            narrative: Enum.random([:narrative_a, :narrative_b]),
            strength: :rand.uniform(),
            timestamp: DateTime.utc_now()
          }
        end)

      data = %{source: :media, samples: samples}
      opts = %{sensitivity: :high, min_confidence: 0.0}

      {:ok, shifts} = DiscourseAnalyzer.detect_shifts(data, opts)

      for shift <- shifts do
        assert Map.has_key?(shift, :shift_type)
        assert shift.shift_type in [:overton_window, :framing, :narrative_dominance]
        assert Map.has_key?(shift, :magnitude)
        assert is_float(shift.magnitude)
        assert Map.has_key?(shift, :direction)
        assert Map.has_key?(shift, :detected_at)
        assert Map.has_key?(shift, :evidence)
        assert is_list(shift.evidence)
        assert Map.has_key?(shift, :confidence)
      end
    end

    test "shifts are sorted by magnitude descending" do
      samples =
        Enum.map(1..15, fn i ->
          %{content: "sample #{i}", position: Enum.random([:radical, :acceptable]),
            frame: Enum.random([:a, :b, :c]), narrative: Enum.random([:x, :y]),
            strength: :rand.uniform(), timestamp: DateTime.utc_now()}
        end)

      data = %{source: :media, samples: samples}
      {:ok, shifts} = DiscourseAnalyzer.detect_shifts(data, %{sensitivity: :high, min_confidence: 0.0})

      if length(shifts) > 1 do
        magnitudes = Enum.map(shifts, & &1.magnitude)
        assert magnitudes == Enum.sort(magnitudes, :desc)
      end
    end

    test "returns error for non-map data" do
      assert {:error, :invalid_discourse_data} =
               DiscourseAnalyzer.detect_shifts("not a map", @valid_options)
    end

    test "returns error for non-map options" do
      assert {:error, :invalid_options} =
               DiscourseAnalyzer.detect_shifts(@valid_data, "not a map")
    end

    test "works with empty samples" do
      data = %{source: :media, samples: []}
      assert {:ok, shifts} = DiscourseAnalyzer.detect_shifts(data, @valid_options)
      assert is_list(shifts)
    end

    test "works with minimal input" do
      assert {:ok, shifts} = DiscourseAnalyzer.detect_shifts(%{}, %{})
      assert is_list(shifts)
    end

    test "sensitivity levels affect detection" do
      # High sensitivity should potentially detect more shifts due to lower thresholds
      # This tests that the code handles all sensitivity values without error
      data = %{samples: [%{content: "a", frame: :x}, %{content: "b", frame: :y}]}

      for sensitivity <- [:low, :medium, :high] do
        assert {:ok, _shifts} = DiscourseAnalyzer.detect_shifts(data, %{sensitivity: sensitivity})
      end
    end
  end

  describe "track_overton_window/2" do
    test "returns ok tuple with overton tracking data" do
      assert {:ok, result} = DiscourseAnalyzer.track_overton_window(:climate_policy, %{})

      assert result.topic == :climate_policy
      assert result.current_position in [:unthinkable, :radical, :acceptable, :sensible, :popular, :policy]
      assert result.trend in [:expanding, :contracting, :stable]
      assert is_number(result.velocity)
      assert is_map(result.boundaries)
      assert Map.has_key?(result.boundaries, :lower)
      assert Map.has_key?(result.boundaries, :upper)
      assert %DateTime{} = result.analyzed_at
    end

    test "works with string topic" do
      assert {:ok, result} = DiscourseAnalyzer.track_overton_window("universal_income", %{})
      assert result.topic == "universal_income"
    end

    test "works with atom topic" do
      assert {:ok, result} = DiscourseAnalyzer.track_overton_window(:immigration, %{})
      assert result.topic == :immigration
    end
  end

  describe "analyze_framing/2" do
    test "returns ok tuple with framing analysis" do
      data = %{samples: [
        %{frame: :economic, emphasis: [:cost], context: :policy, timestamp: DateTime.utc_now()},
        %{frame: :economic, emphasis: [:growth], context: :policy, timestamp: DateTime.utc_now()},
        %{frame: :moral, emphasis: [:justice], context: :social, timestamp: DateTime.utc_now()}
      ]}

      assert {:ok, result} = DiscourseAnalyzer.analyze_framing(data, %{})
      assert Map.has_key?(result, :dominant_frame)
      assert Map.has_key?(result, :competing_frames)
      assert is_list(result.competing_frames)
      assert Map.has_key?(result, :frame_diversity)
      assert is_float(result.frame_diversity)
      assert Map.has_key?(result, :stability)
      assert %DateTime{} = result.analyzed_at
    end

    test "dominant frame is the most frequent" do
      data = %{samples: [
        %{frame: :security},
        %{frame: :security},
        %{frame: :security},
        %{frame: :economic},
        %{frame: :moral}
      ]}

      {:ok, result} = DiscourseAnalyzer.analyze_framing(data, %{})
      assert result.dominant_frame == :security
    end

    test "frame diversity is 1.0 when all frames are unique" do
      data = %{samples: [
        %{frame: :a},
        %{frame: :b},
        %{frame: :c}
      ]}

      {:ok, result} = DiscourseAnalyzer.analyze_framing(data, %{})
      assert result.frame_diversity == 1.0
    end

    test "frame diversity is lower when frames repeat" do
      data = %{samples: [
        %{frame: :a},
        %{frame: :a},
        %{frame: :a},
        %{frame: :b}
      ]}

      {:ok, result} = DiscourseAnalyzer.analyze_framing(data, %{})
      assert result.frame_diversity == 0.5
    end

    test "handles empty samples" do
      data = %{samples: []}
      {:ok, result} = DiscourseAnalyzer.analyze_framing(data, %{})
      assert result.frame_diversity == 0.0
    end
  end

  describe "measure_narrative_dominance/2" do
    test "returns ok tuple with dominance measurement" do
      data = %{samples: [
        %{narrative: :narrative_a, strength: 0.8, timestamp: DateTime.utc_now()},
        %{narrative: :narrative_a, strength: 0.7, timestamp: DateTime.utc_now()},
        %{narrative: :narrative_b, strength: 0.5, timestamp: DateTime.utc_now()}
      ]}

      assert {:ok, result} = DiscourseAnalyzer.measure_narrative_dominance(data, %{})
      assert Map.has_key?(result, :top_narrative)
      assert Map.has_key?(result, :dominance_scores)
      assert is_map(result.dominance_scores)
      assert Map.has_key?(result, :concentration)
      assert is_float(result.concentration)
      assert Map.has_key?(result, :plurality)
      assert Map.has_key?(result, :stability)
      assert %DateTime{} = result.measured_at
    end

    test "top narrative is the most frequent" do
      data = %{samples: [
        %{narrative: :alpha, strength: 0.5},
        %{narrative: :alpha, strength: 0.5},
        %{narrative: :alpha, strength: 0.5},
        %{narrative: :beta, strength: 0.5}
      ]}

      {:ok, result} = DiscourseAnalyzer.measure_narrative_dominance(data, %{})
      assert result.top_narrative == :alpha
    end

    test "handles empty samples" do
      data = %{samples: []}
      {:ok, result} = DiscourseAnalyzer.measure_narrative_dominance(data, %{})
      assert result.top_narrative == :none
      assert result.dominance_scores == %{}
      assert result.concentration == 0.0
    end

    test "dominance scores sum to approximately 1.0" do
      data = %{samples: [
        %{narrative: :a, strength: 0.5},
        %{narrative: :b, strength: 0.5},
        %{narrative: :c, strength: 0.5}
      ]}

      {:ok, result} = DiscourseAnalyzer.measure_narrative_dominance(data, %{})
      score_sum = result.dominance_scores |> Map.values() |> Enum.sum()
      assert_in_delta score_sum, 1.0, 0.01
    end

    test "plurality reflects lead over second place" do
      data = %{samples: [
        %{narrative: :leader, strength: 0.5},
        %{narrative: :leader, strength: 0.5},
        %{narrative: :leader, strength: 0.5},
        %{narrative: :second, strength: 0.5}
      ]}

      {:ok, result} = DiscourseAnalyzer.measure_narrative_dominance(data, %{})
      assert result.plurality > 0
    end

    test "concentration (HHI) is between 0 and 1" do
      data = %{samples: [
        %{narrative: :a},
        %{narrative: :b},
        %{narrative: :c}
      ]}

      {:ok, result} = DiscourseAnalyzer.measure_narrative_dominance(data, %{})
      assert result.concentration >= 0.0 and result.concentration <= 1.0
    end
  end
end
