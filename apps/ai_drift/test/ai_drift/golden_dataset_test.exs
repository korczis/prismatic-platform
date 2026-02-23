defmodule AiDrift.GoldenDatasetTest do
  use ExUnit.Case, async: true

  alias AiDrift.{Decision, GoldenDataset}

  describe "load/0" do
    test "returns 100 golden cases" do
      {:ok, cases} = GoldenDataset.load()
      assert length(cases) == 100
    end

    test "includes both drift and no-drift cases" do
      {:ok, cases} = GoldenDataset.load()
      no_drift = Enum.count(cases, &(not &1.expected_drift))
      drift = Enum.count(cases, & &1.expected_drift)

      assert no_drift >= 50, "expected at least 50 no-drift cases, got #{no_drift}"
      assert drift >= 30, "expected at least 30 drift cases, got #{drift}"
    end

    test "each case has valid distributions" do
      {:ok, cases} = GoldenDataset.load()

      Enum.each(cases, fn c ->
        assert match?([_ | _], c.reference)
        assert match?([_ | _], c.observed)
        assert is_binary(c.id)
        assert is_binary(c.description)
        assert is_boolean(c.expected_drift)
      end)
    end

    test "unique IDs" do
      {:ok, cases} = GoldenDataset.load()
      ids = Enum.map(cases, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end
  end

  describe "validate/2" do
    test "reports accuracy for matching decisions" do
      {:ok, cases} = GoldenDataset.load()

      decisions =
        Enum.map(cases, fn c ->
          %Decision{
            detected: c.expected_drift,
            probability: if(c.expected_drift, do: 0.9, else: 0.1),
            threshold: 0.5,
            policy_version: "test"
          }
        end)

      {:ok, result} = GoldenDataset.validate(decisions, cases)
      assert result.accuracy == 1.0
      assert result.errors == []
      assert result.has_true_negatives == true
    end

    test "reports errors for mismatches" do
      {:ok, cases} = GoldenDataset.load()

      decisions =
        Enum.map(cases, fn _c ->
          %Decision{
            detected: true,
            probability: 0.9,
            threshold: 0.5,
            policy_version: "test"
          }
        end)

      {:ok, result} = GoldenDataset.validate(decisions, cases)
      assert result.accuracy < 1.0
      assert result.errors != []
    end

    test "rejects mismatched lengths" do
      {:ok, cases} = GoldenDataset.load()
      assert {:error, _} = GoldenDataset.validate([], cases)
    end
  end
end
