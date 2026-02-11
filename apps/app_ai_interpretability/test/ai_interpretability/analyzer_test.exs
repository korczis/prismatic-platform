defmodule AppAiInterpretability.AnalyzerTest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.Analyzer

  @valid_subject %{
    features: %{"age" => 35.0, "income" => 50000.0, "score" => 720.0},
    output: 0.85
  }

  describe "new/1" do
    test "creates analyzer with default config" do
      analyzer = Analyzer.new()
      assert %Analyzer{} = analyzer
      assert analyzer.config == %{}
    end

    test "creates analyzer with custom config" do
      analyzer = Analyzer.new(method: :shap, top_k: 5)
      assert analyzer.config == %{method: :shap, top_k: 5}
    end
  end

  describe "counterfactuals/2" do
    test "generates counterfactuals for valid subject" do
      assert {:ok, result} = Analyzer.counterfactuals(@valid_subject)
      assert is_list(result)
      assert length(result) > 0
    end

    test "counterfactuals have required structure" do
      {:ok, result} = Analyzer.counterfactuals(@valid_subject)

      Enum.each(result, fn cf ->
        assert Map.has_key?(cf, :changes)
        assert Map.has_key?(cf, :original)
        assert Map.has_key?(cf, :outcome)
        assert Map.has_key?(cf, :distance)
        assert Map.has_key?(cf, :plausibility)
        assert Map.has_key?(cf, :rank)
        assert is_float(cf.distance)
        assert is_float(cf.plausibility)
        assert cf.plausibility > 0.0
        assert cf.plausibility <= 1.0
      end)
    end

    test "respects count option" do
      assert {:ok, result} = Analyzer.counterfactuals(@valid_subject, count: 1)
      assert length(result) == 1
    end

    test "returns error for invalid subject" do
      assert {:error, :invalid_subject} = Analyzer.counterfactuals("invalid")
      assert {:error, :invalid_subject} = Analyzer.counterfactuals(%{no_features: true})
    end
  end

  describe "Alignable trait: assess_alignment/3" do
    test "assesses alignment using interpretability" do
      analyzer = Analyzer.new()
      assert {:ok, result} = Analyzer.assess_alignment(analyzer, @valid_subject, [])
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :evidence)
      assert Map.has_key?(result, :timestamp)
      assert is_float(result.score)
      assert result.score >= 0.0 and result.score <= 1.0
    end

    test "returns error for invalid subject" do
      analyzer = Analyzer.new()
      assert {:error, _} = Analyzer.assess_alignment(analyzer, "invalid", [])
    end
  end

  describe "Alignable trait: enforce_alignment/3" do
    test "returns enforcement pending" do
      analyzer = Analyzer.new()

      assert {:ok, :enforcement_pending} =
               Analyzer.enforce_alignment(analyzer, @valid_subject, [])
    end
  end

  describe "Interpretable trait: explain/3" do
    test "explains via SHAP by default" do
      analyzer = Analyzer.new()
      assert {:ok, result} = Analyzer.explain(analyzer, @valid_subject, [])
      assert Map.has_key?(result, :contributions)
    end

    test "explains via LIME when specified" do
      analyzer = Analyzer.new()
      assert {:ok, result} = Analyzer.explain(analyzer, @valid_subject, method: :lime)
      assert Map.has_key?(result, :coefficients)
    end
  end

  describe "Interpretable trait: feature_importance/3" do
    test "computes feature importance" do
      analyzer = Analyzer.new()
      assert {:ok, result} = Analyzer.feature_importance(analyzer, @valid_subject, [])
      assert is_list(result)
      assert length(result) > 0

      first = hd(result)
      assert Map.has_key?(first, :feature)
      assert Map.has_key?(first, :weight)
      assert Map.has_key?(first, :direction)
      assert first.direction in [:positive, :negative]
    end
  end

  describe "Observable trait" do
    test "subscribe returns ok with ref" do
      analyzer = Analyzer.new()
      assert {:ok, ref} = Analyzer.subscribe(analyzer, [:test], fn _, _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event returns ok" do
      analyzer = Analyzer.new()
      assert :ok = Analyzer.emit_event(analyzer, :test, %{})
    end
  end

  describe "Configurable trait" do
    test "configure updates adapter config" do
      analyzer = Analyzer.new()
      assert {:ok, updated} = Analyzer.configure(analyzer, %{method: :lime}, [])
      assert updated.config == %{method: :lime}
    end

    test "get_config returns current config" do
      analyzer = Analyzer.new(method: :shap)
      assert {:ok, config} = Analyzer.get_config(analyzer)
      assert config == %{method: :shap}
    end
  end

  describe "trait registration" do
    test "reports implemented traits" do
      traits = Analyzer.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.Interpretable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
    end
  end
end
