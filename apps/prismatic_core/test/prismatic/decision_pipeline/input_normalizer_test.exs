defmodule Prismatic.DecisionPipeline.InputNormalizerTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.InputNormalizer

  test "name/0 returns canonical atom" do
    assert InputNormalizer.name() == :input_normalizer
  end

  describe "normalize/1" do
    test "atomizes well-known string keys" do
      input = %{"signals" => [%{"x" => 1}], "weights" => %{"a" => 0.5}}

      assert {:ok, normalized} = InputNormalizer.normalize(input)
      assert normalized.signals == [%{"x" => 1}]
      assert normalized.weights == %{"a" => 0.5}
    end

    test "fills in defaults for missing fields" do
      assert {:ok, normalized} = InputNormalizer.normalize(%{})

      assert normalized.domain == :generic
      assert normalized.signals == []
      assert normalized.weights == %{}
      assert normalized.evidence == []
      assert normalized.hypotheses == []
    end

    test "preserves caller-supplied keys" do
      assert {:ok, normalized} = InputNormalizer.normalize(%{custom: 42})
      assert normalized.custom == 42
    end

    test "rejects non-map input" do
      assert {:error, {:invalid_input, "bad"}} = InputNormalizer.normalize("bad")
    end
  end

  describe "run/2" do
    test "writes to :normalized slot" do
      decision = Decision.new(%{signals: []})
      assert {:ok, %Decision{normalized: normalized}} = InputNormalizer.run(decision, [])
      assert is_map(normalized)
      assert normalized.signals == []
    end
  end
end
