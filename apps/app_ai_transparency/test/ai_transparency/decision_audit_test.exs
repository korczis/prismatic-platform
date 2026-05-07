defmodule AppAiTransparency.DecisionAuditTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.DecisionAudit

  setup do
    DecisionAudit.init()
    :ok
  end

  defp unique_id(prefix) do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end

  defp valid_spec(overrides \\ %{}) do
    Map.merge(
      %{
        decision_id: unique_id("dec"),
        system_id: unique_id("sys"),
        action: :classify,
        reasoning: "High confidence prediction based on feature analysis",
        inputs: %{features: [0.1, 0.9, 0.5]},
        outputs: %{class: :positive, probability: 0.95},
        confidence: 0.88
      },
      overrides
    )
  end

  describe "log/1" do
    test "logs a valid decision" do
      spec = valid_spec()
      assert {:ok, entry} = DecisionAudit.log(spec)
      assert entry.decision_id == spec.decision_id
      assert entry.system_id == spec.system_id
      assert entry.action == :classify
      assert entry.reasoning == "High confidence prediction based on feature analysis"
      assert entry.confidence == 0.88
      assert %DateTime{} = entry.logged_at
    end

    test "logs with metadata" do
      spec = valid_spec(%{metadata: %{environment: :production}})
      assert {:ok, entry} = DecisionAudit.log(spec)
      assert entry.metadata == %{environment: :production}
    end

    test "rejects missing decision_id" do
      spec = valid_spec() |> Map.delete(:decision_id)
      assert {:error, :missing_decision_id} = DecisionAudit.log(spec)
    end

    test "rejects missing system_id" do
      spec = valid_spec() |> Map.delete(:system_id)
      assert {:error, :missing_system_id} = DecisionAudit.log(spec)
    end

    test "rejects missing action" do
      spec = valid_spec() |> Map.delete(:action)
      assert {:error, :missing_action} = DecisionAudit.log(spec)
    end

    test "rejects missing reasoning" do
      spec = valid_spec() |> Map.delete(:reasoning)
      assert {:error, :missing_reasoning} = DecisionAudit.log(spec)
    end

    test "rejects missing inputs" do
      spec = valid_spec() |> Map.delete(:inputs)
      assert {:error, :missing_inputs} = DecisionAudit.log(spec)
    end

    test "rejects missing outputs" do
      spec = valid_spec() |> Map.delete(:outputs)
      assert {:error, :missing_outputs} = DecisionAudit.log(spec)
    end

    test "rejects missing confidence" do
      spec = valid_spec() |> Map.delete(:confidence)
      assert {:error, :missing_confidence} = DecisionAudit.log(spec)
    end

    test "rejects non-numeric confidence" do
      spec = valid_spec(%{confidence: "high"})
      assert {:error, :invalid_confidence} = DecisionAudit.log(spec)
    end

    test "rejects confidence below 0" do
      spec = valid_spec(%{confidence: -0.1})
      assert {:error, :confidence_out_of_range} = DecisionAudit.log(spec)
    end

    test "rejects confidence above 1" do
      spec = valid_spec(%{confidence: 1.1})
      assert {:error, :confidence_out_of_range} = DecisionAudit.log(spec)
    end

    test "accepts boundary confidence values" do
      assert {:ok, _} = DecisionAudit.log(valid_spec(%{confidence: 0.0}))
      assert {:ok, _} = DecisionAudit.log(valid_spec(%{confidence: 1.0}))
    end
  end

  describe "get/1" do
    test "retrieves existing decision" do
      spec = valid_spec()
      {:ok, _} = DecisionAudit.log(spec)
      assert {:ok, entry} = DecisionAudit.get(spec.decision_id)
      assert entry.decision_id == spec.decision_id
    end

    test "returns not_found for missing decision" do
      assert {:error, :not_found} = DecisionAudit.get(unique_id("nonexistent"))
    end
  end

  describe "list/1" do
    test "lists decisions by system_id" do
      sys_id = unique_id("sys")
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id}))
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, action: :reject}))

      assert {:ok, entries} = DecisionAudit.list(system_id: sys_id)
      assert length(entries) == 2
    end

    test "returns empty for unknown system_id" do
      assert {:ok, []} = DecisionAudit.list(system_id: unique_id("unknown"))
    end

    test "filters by system_id" do
      sys1 = unique_id("sys1")
      sys2 = unique_id("sys2")
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys1}))
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys2}))

      assert {:ok, filtered} = DecisionAudit.list(system_id: sys1)
      assert length(filtered) == 1
      assert hd(filtered).system_id == sys1
    end

    test "filters by action" do
      sys_id = unique_id("sys")
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, action: :classify}))
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, action: :reject}))

      assert {:ok, filtered} = DecisionAudit.list(system_id: sys_id, action: :classify)
      assert length(filtered) == 1
      assert hd(filtered).action == :classify
    end

    test "filters by minimum confidence" do
      sys_id = unique_id("sys")
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, confidence: 0.9}))
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, confidence: 0.3}))

      assert {:ok, filtered} = DecisionAudit.list(system_id: sys_id, min_confidence: 0.5)
      assert length(filtered) == 1
      assert hd(filtered).confidence >= 0.5
    end

    test "limits results" do
      sys_id = unique_id("sys")

      for _ <- 1..5 do
        {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id}))
      end

      assert {:ok, limited} = DecisionAudit.list(system_id: sys_id, limit: 3)
      assert length(limited) == 3
    end
  end

  describe "search/1" do
    test "searches by query in reasoning" do
      sys_id = unique_id("sys")

      {:ok, _} =
        DecisionAudit.log(
          valid_spec(%{system_id: sys_id, reasoning: "Unique alpha bravo reasoning"})
        )

      {:ok, _} =
        DecisionAudit.log(valid_spec(%{system_id: sys_id, reasoning: "Low score detected"}))

      assert {:ok, results} = DecisionAudit.search(system_id: sys_id, query: "alpha bravo")
      assert length(results) == 1
    end

    test "searches with confidence range" do
      sys_id = unique_id("sys")
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, confidence: 0.88}))
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id, confidence: 0.3}))

      assert {:ok, results} =
               DecisionAudit.search(system_id: sys_id, confidence_range: {0.5, 1.0})

      assert length(results) == 1
      assert hd(results).confidence >= 0.5
    end

    test "returns empty when no matches" do
      sys_id = unique_id("sys")
      {:ok, _} = DecisionAudit.log(valid_spec(%{system_id: sys_id}))

      assert {:ok, []} =
               DecisionAudit.search(system_id: sys_id, query: "zzz_nonexistent_term_zzz")
    end

    test "case-insensitive query search" do
      sys_id = unique_id("sys")

      {:ok, _} =
        DecisionAudit.log(valid_spec(%{system_id: sys_id, reasoning: "Feature Analysis result"}))

      assert {:ok, results} = DecisionAudit.search(system_id: sys_id, query: "FEATURE ANALYSIS")
      assert length(results) == 1
    end
  end

  describe "validate/1" do
    test "accepts valid spec" do
      assert :ok = DecisionAudit.validate(valid_spec())
    end

    test "rejects missing required fields" do
      assert {:error, :missing_decision_id} = DecisionAudit.validate(%{})
    end

    # Wave 28: pin priority order of `with`-chain after cyclomatic-12 refactor.
    # Each missing-key error must surface BEFORE later checks consider their
    # respective fields, so adding a new validation in the wrong position
    # would shift error atoms and break callers.
    for {key, error} <- [
          {:decision_id, :missing_decision_id},
          {:system_id, :missing_system_id},
          {:action, :missing_action},
          {:reasoning, :missing_reasoning},
          {:inputs, :missing_inputs},
          {:outputs, :missing_outputs},
          {:confidence, :missing_confidence}
        ] do
      test "rejects spec missing :#{key}" do
        spec = Map.delete(valid_spec(), unquote(key))
        assert {:error, unquote(error)} = DecisionAudit.validate(spec)
      end
    end

    test "rejects non-numeric confidence (string, nil, atom)" do
      assert {:error, :invalid_confidence} =
               DecisionAudit.validate(valid_spec(%{confidence: "high"}))

      assert {:error, :invalid_confidence} =
               DecisionAudit.validate(valid_spec(%{confidence: nil}))

      assert {:error, :invalid_confidence} =
               DecisionAudit.validate(valid_spec(%{confidence: :high}))
    end

    test "rejects confidence outside [0.0, 1.0]" do
      assert {:error, :confidence_out_of_range} =
               DecisionAudit.validate(valid_spec(%{confidence: -0.1}))

      assert {:error, :confidence_out_of_range} =
               DecisionAudit.validate(valid_spec(%{confidence: 1.1}))
    end

    test "accepts boundary confidence 0.0 and 1.0" do
      assert :ok = DecisionAudit.validate(valid_spec(%{confidence: 0.0}))
      assert :ok = DecisionAudit.validate(valid_spec(%{confidence: 1.0}))
    end
  end
end
