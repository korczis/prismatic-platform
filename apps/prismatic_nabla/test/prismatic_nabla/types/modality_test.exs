defmodule PrismaticNabla.Types.ModalityTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Types.Modality module.

  Tests all public functions including:
  - Modality.all/0 - Get all valid modalities
  - Modality.valid?/1 - Check modality validity
  - Modality.weight/1 - Get modality weight
  - Modality.combined_weight/1 - Calculate combined weight
  - Modality.default/0 - Get default modality
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Types.Modality

  describe "all/0" do
    test "returns all valid modality types" do
      modalities = Modality.all()

      assert is_list(modalities)
      assert length(modalities) == 6
    end

    test "includes visual modality" do
      assert :visual in Modality.all()
    end

    test "includes textual modality" do
      assert :textual in Modality.all()
    end

    test "includes auditory modality" do
      assert :auditory in Modality.all()
    end

    test "includes structured modality" do
      assert :structured in Modality.all()
    end

    test "includes temporal modality" do
      assert :temporal in Modality.all()
    end

    test "includes unknown modality" do
      assert :unknown in Modality.all()
    end

    test "returns only atoms" do
      assert Enum.all?(Modality.all(), &is_atom/1)
    end

    test "returns consistent results on multiple calls" do
      first_call = Modality.all()
      second_call = Modality.all()

      assert first_call == second_call
    end
  end

  describe "valid?/1" do
    test "returns true for visual modality" do
      assert Modality.valid?(:visual) == true
    end

    test "returns true for textual modality" do
      assert Modality.valid?(:textual) == true
    end

    test "returns true for auditory modality" do
      assert Modality.valid?(:auditory) == true
    end

    test "returns true for structured modality" do
      assert Modality.valid?(:structured) == true
    end

    test "returns true for temporal modality" do
      assert Modality.valid?(:temporal) == true
    end

    test "returns true for unknown modality" do
      assert Modality.valid?(:unknown) == true
    end

    test "returns false for invalid atom" do
      assert Modality.valid?(:invalid) == false
    end

    test "returns false for string input" do
      assert Modality.valid?("visual") == false
    end

    test "returns false for integer input" do
      assert Modality.valid?(1) == false
    end

    test "returns false for nil input" do
      assert Modality.valid?(nil) == false
    end

    test "returns false for map input" do
      assert Modality.valid?(%{type: :visual}) == false
    end

    test "returns false for list input" do
      assert Modality.valid?([:visual]) == false
    end

    test "returns false for empty string" do
      assert Modality.valid?("") == false
    end

    test "returns false for similar but different atoms" do
      assert Modality.valid?(:Visual) == false
      assert Modality.valid?(:VISUAL) == false
      assert Modality.valid?(:text) == false
      assert Modality.valid?(:audio) == false
    end

    test "all returned modalities from all/0 are valid" do
      for modality <- Modality.all() do
        assert Modality.valid?(modality) == true,
               "Expected #{inspect(modality)} to be valid"
      end
    end
  end

  describe "default/0" do
    test "returns unknown as default modality" do
      assert Modality.default() == :unknown
    end

    test "default modality is valid" do
      assert Modality.valid?(Modality.default()) == true
    end

    test "default modality is in all modalities list" do
      assert Modality.default() in Modality.all()
    end
  end

  describe "weight/1" do
    test "returns 1.0 for visual modality (highest)" do
      assert Modality.weight(:visual) == 1.0
    end

    test "returns 0.9 for textual modality" do
      assert Modality.weight(:textual) == 0.9
    end

    test "returns 0.8 for auditory modality" do
      assert Modality.weight(:auditory) == 0.8
    end

    test "returns 0.85 for structured modality" do
      assert Modality.weight(:structured) == 0.85
    end

    test "returns 0.7 for temporal modality" do
      assert Modality.weight(:temporal) == 0.7
    end

    test "returns 0.5 for unknown modality (lowest)" do
      assert Modality.weight(:unknown) == 0.5
    end

    test "returns 0.5 for invalid modality (fallback)" do
      assert Modality.weight(:invalid) == 0.5
    end

    test "all weights are between 0 and 1" do
      for modality <- Modality.all() do
        weight = Modality.weight(modality)

        assert weight >= 0.0 and weight <= 1.0,
               "Weight for #{inspect(modality)} should be between 0 and 1, got #{weight}"
      end
    end

    test "visual has higher weight than textual" do
      assert Modality.weight(:visual) > Modality.weight(:textual)
    end

    test "textual has higher weight than auditory" do
      assert Modality.weight(:textual) > Modality.weight(:auditory)
    end

    test "structured has higher weight than temporal" do
      assert Modality.weight(:structured) > Modality.weight(:temporal)
    end

    test "temporal has higher weight than unknown" do
      assert Modality.weight(:temporal) > Modality.weight(:unknown)
    end

    test "weights form a sensible hierarchy" do
      weights =
        Modality.all()
        |> Enum.map(&{&1, Modality.weight(&1)})
        |> Enum.sort_by(fn {_, w} -> -w end)

      # Visual should be highest
      assert {:visual, 1.0} == hd(weights)
      # Unknown should be lowest
      assert {:unknown, 0.5} == List.last(weights)
    end
  end

  describe "combined_weight/1" do
    test "returns 0.5 for empty list" do
      assert Modality.combined_weight([]) == 0.5
    end

    test "returns single modality weight for single-element list" do
      assert Modality.combined_weight([:visual]) == 1.0
      assert Modality.combined_weight([:textual]) == 0.9
      assert Modality.combined_weight([:unknown]) == 0.5
    end

    test "returns average weight for two modalities" do
      # visual (1.0) + textual (0.9) = 1.9 / 2 = 0.95
      assert Modality.combined_weight([:visual, :textual]) == 0.95
    end

    test "returns average weight for three modalities" do
      # visual (1.0) + textual (0.9) + auditory (0.8) = 2.7 / 3 = 0.9
      assert Modality.combined_weight([:visual, :textual, :auditory]) == 0.9
    end

    test "returns average weight for all modalities" do
      all_modalities = Modality.all()
      combined = Modality.combined_weight(all_modalities)

      expected_sum = 1.0 + 0.9 + 0.8 + 0.85 + 0.7 + 0.5
      expected_avg = expected_sum / 6

      assert_in_delta combined, expected_avg, 0.0001
    end

    test "handles duplicate modalities" do
      # visual (1.0) + visual (1.0) = 2.0 / 2 = 1.0
      assert Modality.combined_weight([:visual, :visual]) == 1.0

      # textual (0.9) + textual (0.9) + textual (0.9) = 2.7 / 3 = 0.9
      assert Modality.combined_weight([:textual, :textual, :textual]) == 0.9
    end

    test "handles mixed valid and invalid modalities" do
      # invalid modalities get 0.5 weight
      # visual (1.0) + invalid (0.5) = 1.5 / 2 = 0.75
      assert Modality.combined_weight([:visual, :invalid]) == 0.75
    end

    test "combined weight with visual and unknown" do
      # visual (1.0) + unknown (0.5) = 1.5 / 2 = 0.75
      assert Modality.combined_weight([:visual, :unknown]) == 0.75
    end

    test "combined weight with temporal and auditory" do
      # temporal (0.7) + auditory (0.8) = 1.5 / 2 = 0.75
      assert Modality.combined_weight([:temporal, :auditory]) == 0.75
    end

    test "combined weight for multi-modal perception (4 modalities)" do
      modalities = [:visual, :textual, :auditory, :structured]
      combined = Modality.combined_weight(modalities)

      # 1.0 + 0.9 + 0.8 + 0.85 = 3.55 / 4 = 0.8875
      assert_in_delta combined, 0.8875, 0.0001
    end

    test "order of modalities does not affect result" do
      list1 = [:visual, :textual, :auditory]
      list2 = [:auditory, :visual, :textual]
      list3 = [:textual, :auditory, :visual]

      assert Modality.combined_weight(list1) == Modality.combined_weight(list2)
      assert Modality.combined_weight(list2) == Modality.combined_weight(list3)
    end

    test "returns float type" do
      assert is_float(Modality.combined_weight([:visual]))
      assert is_float(Modality.combined_weight([:visual, :textual]))
      assert is_float(Modality.combined_weight([]))
    end
  end

  describe "modality type behavior" do
    test "modalities can be used as map keys" do
      modality_map = %{
        visual: "image data",
        textual: "text data",
        auditory: "sound data"
      }

      assert modality_map[:visual] == "image data"
      assert modality_map[:textual] == "text data"
    end

    test "modalities can be compared with ==" do
      assert :visual == :visual
      assert :textual == :textual
      refute :visual == :textual
    end

    test "modalities work with Enum functions" do
      modalities = [:visual, :textual, :auditory]

      filtered = Enum.filter(modalities, &(&1 != :auditory))
      assert filtered == [:visual, :textual]

      mapped = Enum.map(modalities, &Modality.weight/1)
      assert mapped == [1.0, 0.9, 0.8]
    end
  end
end
