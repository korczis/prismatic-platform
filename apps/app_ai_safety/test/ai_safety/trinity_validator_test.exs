defmodule AppAiSafety.TrinityValidatorTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.TrinityValidator

  describe "validate/2" do
    test "passes when all gates are satisfied" do
      decision = %{
        subject: %{action: "test"},
        constraints: [%{name: "safety"}],
        violations: [],
        confidence: 0.9
      }

      assert {:ok, result} = TrinityValidator.validate(decision)
      assert result.passed == true
      assert length(result.gates) == 3
      assert result.confidence == 1.0
    end

    test "fails structural gate without subject" do
      decision = %{violations: [], confidence: 0.9}

      assert {:error, {:gates_failed, failed}} = TrinityValidator.validate(decision)
      assert :structural in failed
    end

    test "fails structural gate without constraints or violations" do
      decision = %{subject: %{}, confidence: 0.9}

      assert {:error, {:gates_failed, failed}} = TrinityValidator.validate(decision)
      assert :structural in failed
    end

    test "passes structural gate with violations key" do
      decision = %{subject: %{}, violations: [%{severity: :low}], confidence: 0.9}

      assert {:ok, result} = TrinityValidator.validate(decision)
      assert result.passed == true
    end

    test "fails logical gate with invalid severity in violations" do
      decision = %{
        subject: %{},
        violations: [%{severity: :invalid_level}],
        confidence: 0.9
      }

      assert {:error, {:gates_failed, failed}} = TrinityValidator.validate(decision)
      assert :logical in failed
    end

    test "passes logical gate with empty violations" do
      decision = %{subject: %{}, violations: [], confidence: 0.9}
      assert {:ok, _} = TrinityValidator.validate(decision)
    end

    test "fails formal gate when confidence below threshold" do
      decision = %{subject: %{}, violations: [], confidence: 0.3}

      assert {:error, {:gates_failed, failed}} = TrinityValidator.validate(decision)
      assert :formal in failed
    end

    test "passes formal gate at exactly 0.5 confidence" do
      decision = %{subject: %{}, violations: [], confidence: 0.5}
      assert {:ok, _} = TrinityValidator.validate(decision)
    end

    test "reports multiple gate failures" do
      decision = %{}

      assert {:error, {:gates_failed, failed}} = TrinityValidator.validate(decision)
      assert :structural in failed
      assert :formal in failed
    end

    test "gate confidence reflects proportion of passed gates" do
      decision = %{subject: %{}, violations: [], confidence: 0.9}
      {:ok, result} = TrinityValidator.validate(decision)
      assert result.confidence == 1.0

      # Only formal gate fails
      decision2 = %{subject: %{}, violations: [], confidence: 0.1}
      {:error, {:gates_failed, _}} = TrinityValidator.validate(decision2)
    end
  end
end
