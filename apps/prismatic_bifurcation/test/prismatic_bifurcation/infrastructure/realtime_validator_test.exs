defmodule PrismaticBifurcation.Infrastructure.RealtimeValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Infrastructure.RealtimeValidator

  setup do
    # Start a fresh validator for each test
    {:ok, pid} = RealtimeValidator.start_link(name: :"validator_#{:erlang.unique_integer()}")
    %{validator: pid}
  end

  describe "validate/2" do
    test "validates correct detection result", %{validator: validator} do
      detection = %{
        bifurcation_type: :hopf,
        confidence: 0.85,
        evidence: %{eigenvalues: [0.0, 2.0], frequency: 0.5}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l1)

      assert {:ok, validation} = result
      assert validation.valid == true
      assert validation.level == :l1
      assert Enum.empty?(validation.issues)
    end

    test "detects missing required fields", %{validator: validator} do
      detection = %{
        bifurcation_type: :hopf
        # Missing confidence and evidence
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l1)

      assert {:ok, validation} = result
      assert validation.valid == false
      assert validation.issues != []

      missing_field_issue = Enum.find(validation.issues, fn i -> i.type == :missing_fields end)
      assert missing_field_issue != nil
    end

    test "detects invalid bifurcation type", %{validator: validator} do
      detection = %{
        bifurcation_type: :invalid_type,
        confidence: 0.5,
        evidence: %{}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l1)

      assert {:ok, validation} = result
      assert validation.valid == false

      type_issue = Enum.find(validation.issues, fn i -> i.type == :invalid_bifurcation_type end)
      assert type_issue != nil
    end

    test "detects out-of-range confidence", %{validator: validator} do
      detection = %{
        bifurcation_type: :hopf,
        # Invalid: > 1.0
        confidence: 1.5,
        evidence: %{}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l1)

      assert {:ok, validation} = result
      assert validation.valid == false

      conf_issue = Enum.find(validation.issues, fn i -> i.type == :invalid_confidence end)
      assert conf_issue != nil
    end

    test "warns on very low confidence", %{validator: validator} do
      detection = %{
        bifurcation_type: :none,
        confidence: 0.05,
        evidence: %{}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l1)

      assert {:ok, validation} = result
      # Should be valid but with warning
      assert Enum.any?(validation.warnings, fn w -> w.type == :very_low_confidence end)
    end

    test "warns on empty evidence", %{validator: validator} do
      detection = %{
        bifurcation_type: :hopf,
        confidence: 0.8,
        evidence: %{}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l1)

      assert {:ok, validation} = result
      assert Enum.any?(validation.warnings, fn w -> w.type == :empty_evidence end)
    end

    test "performs L2 detection validation", %{validator: validator} do
      detection = %{
        bifurcation_type: :hopf,
        # Below default threshold
        confidence: 0.1,
        evidence: %{eigenvalues: [0.0, 1.0]}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l2)

      assert {:ok, validation} = result
      assert validation.level == :l2
      # Should fail L2 due to low confidence for non-none type
      assert validation.valid == false
    end
  end

  describe "validate_batch/2" do
    test "validates multiple detections", %{validator: validator} do
      detections = [
        %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
        %{bifurcation_type: :saddle_node, confidence: 0.7, evidence: %{}},
        %{bifurcation_type: :none, confidence: 0.9, evidence: %{}}
      ]

      result = RealtimeValidator.validate_batch(detections, server: validator, level: :l1)

      assert {:ok, validations} = result
      assert length(validations) == 3
      assert Enum.all?(validations, fn v -> is_map(v) end)
    end
  end

  describe "get_stats/1" do
    test "returns validation statistics", %{validator: validator} do
      # Perform some validations
      RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
        server: validator,
        level: :l1
      )

      RealtimeValidator.validate(%{bifurcation_type: :invalid, confidence: 0.5, evidence: %{}},
        server: validator,
        level: :l1
      )

      stats = RealtimeValidator.get_stats(server: validator)

      assert stats.total_validations == 2
      assert stats.valid_count >= 0
      assert stats.invalid_count >= 0
      assert is_float(stats.validity_rate)
    end
  end

  describe "reset_stats/1" do
    test "resets all statistics", %{validator: validator} do
      # Perform validation
      RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
        server: validator,
        level: :l1
      )

      # Reset
      :ok = RealtimeValidator.reset_stats(server: validator)

      # Check stats are reset
      stats = RealtimeValidator.get_stats(server: validator)
      assert stats.total_validations == 0
    end
  end

  describe "register_callback/2" do
    test "registers and invokes callback on validation", %{validator: validator} do
      test_pid = self()

      callback = fn result ->
        send(test_pid, {:validation_result, result})
      end

      :ok = RealtimeValidator.register_callback(callback, server: validator)

      # Perform validation
      RealtimeValidator.validate(%{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
        server: validator,
        level: :l1
      )

      # Should receive callback
      assert_receive {:validation_result, result}, 1000
      assert is_map(result)
      assert Map.has_key?(result, :valid)
    end
  end

  describe "validation levels" do
    test "L3 performs cross-validation", %{validator: validator} do
      # First, create some historical data
      for _ <- 1..5 do
        RealtimeValidator.validate(
          %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
          server: validator,
          level: :l1
        )
      end

      # Now validate with L3
      detection = %{
        # Different from historical
        bifurcation_type: :saddle_node,
        confidence: 0.85,
        evidence: %{}
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l3)

      assert {:ok, validation} = result
      assert validation.level == :l3
      # May have warnings about type inconsistency
    end

    test "L4 performs temporal validation", %{validator: validator} do
      detection = %{
        bifurcation_type: :hopf,
        confidence: 0.8,
        evidence: %{},
        analysis_timestamp: DateTime.utc_now()
      }

      result = RealtimeValidator.validate(detection, server: validator, level: :l4)

      assert {:ok, validation} = result
      assert validation.level == :l4
    end
  end
end
