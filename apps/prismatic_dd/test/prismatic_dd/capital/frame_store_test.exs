defmodule PrismaticDd.Capital.FrameStoreTest do
  use ExUnit.Case

  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.FrameStore

  setup do
    # Use a unique temp directory per test
    tmp_dir = Path.join(System.tmp_dir!(), "prismatic_dd_test_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(tmp_dir)

    # Override the data_dir for testing
    original_data_dir = Application.get_env(:prismatic_dd, :data_dir)
    Application.put_env(:prismatic_dd, :data_dir, tmp_dir)

    on_exit(fn ->
      # Restore original data_dir
      if original_data_dir do
        Application.put_env(:prismatic_dd, :data_dir, original_data_dir)
      else
        Application.delete_env(:prismatic_dd, :data_dir)
      end

      # Clean up temp directory
      File.rm_rf!(tmp_dir)
    end)

    %{tmp_dir: tmp_dir}
  end

  defp build_frame(case_id \\ "test-case-001") do
    %Frame{
      case_id: case_id,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      engine_version: "1.0.0",
      scoring_hash: "test-scoring-hash",
      inputs_hash: "abc123def456",
      structural_fragility_score: 45,
      reputational_instability_score: 30,
      capital_exposure_summary: "Moderate capital exposure with manageable risk.",
      conflict_vector_map: [
        %{source: "Entity A", target: "Entity B", type: "financial", severity: :medium}
      ],
      scenarios: [
        %{
          type: :conservative,
          title: "Conservative Scenario",
          probability_hint: "60%",
          bullets: ["Minimal growth", "Stable returns"]
        },
        %{
          type: :realistic,
          title: "Realistic Scenario",
          probability_hint: "30%",
          bullets: ["Moderate growth", "Expected returns"]
        },
        %{
          type: :stress,
          title: "Stress Scenario",
          probability_hint: "10%",
          bullets: ["Market downturn", "Reduced returns"]
        }
      ],
      red_flags: [
        %{name: "Test Flag", severity: :low, evidence_refs: ["ref-1"]}
      ],
      recommendation: :proceed_with_conditions,
      insufficiency: false,
      insufficiency_reasons: []
    }
  end

  describe "save/1" do
    test "saves a frame to disk" do
      frame = build_frame()

      assert :ok = FrameStore.save(frame)

      # Verify file was created
      assert FrameStore.exists?(frame.case_id)
    end

    test "creates case directory if it doesn't exist" do
      frame = build_frame("new-case-dir")

      assert :ok = FrameStore.save(frame)
      assert FrameStore.exists?("new-case-dir")
    end

    test "overwrites existing frame" do
      frame1 = build_frame()
      frame2 = %{frame1 | structural_fragility_score: 99}

      assert :ok = FrameStore.save(frame1)
      assert :ok = FrameStore.save(frame2)

      {:ok, loaded} = FrameStore.load(frame1.case_id)
      assert loaded.structural_fragility_score == 99
    end
  end

  describe "load/1" do
    test "loads a saved frame" do
      frame = build_frame()
      :ok = FrameStore.save(frame)

      {:ok, loaded} = FrameStore.load(frame.case_id)

      assert loaded.case_id == frame.case_id
      assert loaded.structural_fragility_score == frame.structural_fragility_score
      assert loaded.reputational_instability_score == frame.reputational_instability_score
      assert loaded.recommendation == frame.recommendation
      assert loaded.insufficiency == frame.insufficiency
    end

    test "returns not_found for non-existent case" do
      assert {:error, :not_found} = FrameStore.load("non-existent-case")
    end

    test "preserves all frame fields through save/load cycle" do
      frame = build_frame()
      :ok = FrameStore.save(frame)

      {:ok, loaded} = FrameStore.load(frame.case_id)

      assert loaded.case_id == frame.case_id
      assert loaded.engine_version == frame.engine_version
      assert loaded.scoring_hash == frame.scoring_hash
      assert loaded.inputs_hash == frame.inputs_hash
      assert loaded.structural_fragility_score == frame.structural_fragility_score
      assert loaded.reputational_instability_score == frame.reputational_instability_score
      assert loaded.capital_exposure_summary == frame.capital_exposure_summary
      assert loaded.recommendation == frame.recommendation
      assert loaded.insufficiency == frame.insufficiency
      assert loaded.insufficiency_reasons == frame.insufficiency_reasons
      assert loaded.osint_enhanced == frame.osint_enhanced
    end

    test "handles frame with OSINT enhancement" do
      frame = %{
        build_frame()
        | osint_enhanced: true,
          findings_hash: "findings_hash_123",
          osint_findings_summary: %{"total" => 5, "high_risk" => 2}
      }

      :ok = FrameStore.save(frame)
      {:ok, loaded} = FrameStore.load(frame.case_id)

      assert loaded.osint_enhanced == true
      assert loaded.findings_hash == "findings_hash_123"
      assert loaded.osint_findings_summary == %{"total" => 5, "high_risk" => 2}
    end
  end

  describe "exists?/1" do
    test "returns true for existing frame" do
      frame = build_frame()
      :ok = FrameStore.save(frame)

      assert FrameStore.exists?(frame.case_id)
    end

    test "returns false for non-existent frame" do
      refute FrameStore.exists?("non-existent-case")
    end
  end

  describe "multiple cases" do
    test "stores and retrieves multiple frames independently" do
      frame1 = build_frame("case-A")
      frame2 = build_frame("case-B") |> Map.put(:structural_fragility_score, 80)
      frame3 = build_frame("case-C") |> Map.put(:recommendation, :halt)

      :ok = FrameStore.save(frame1)
      :ok = FrameStore.save(frame2)
      :ok = FrameStore.save(frame3)

      {:ok, loaded1} = FrameStore.load("case-A")
      {:ok, loaded2} = FrameStore.load("case-B")
      {:ok, loaded3} = FrameStore.load("case-C")

      assert loaded1.structural_fragility_score == 45
      assert loaded2.structural_fragility_score == 80
      assert loaded3.recommendation == :halt
    end
  end
end
