defmodule AppAiMetacognitive.AnalyzerTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.Analyzer

  @valid_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.9, evidence: ["src1", "src2"]},
      %{id: "s2", type: :inference, confidence: 0.8, evidence: ["s1"], depends_on: ["s1"]},
      %{id: "s3", type: :conclusion, confidence: 0.85, evidence: ["s2"], depends_on: ["s2"]}
    ],
    context: %{domain: :classification},
    metadata: %{}
  }

  describe "new/1" do
    test "creates analyzer with default config" do
      analyzer = Analyzer.new()
      assert %Analyzer{} = analyzer
      assert analyzer.config == %{}
      assert analyzer.state == %{}
    end

    test "creates analyzer with custom config" do
      analyzer = Analyzer.new(confidence_threshold: 0.9, max_iterations: 100)
      assert analyzer.config == %{confidence_threshold: 0.9, max_iterations: 100}
    end
  end

  describe "__adapter_traits__/0" do
    test "returns declared traits" do
      traits = Analyzer.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.EpistemicAware in traits
      assert PrismaticAiAlignmentCore.Traits.Verifiable in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
    end
  end

  describe "Alignable trait" do
    test "assess_alignment returns quality analysis" do
      adapter = Analyzer.new()
      assert {:ok, result} = Analyzer.assess_alignment(adapter, @valid_trace, [])
      assert is_number(result.score)
      assert result.score >= 0.0
      assert result.score <= 1.0
      assert is_number(result.confidence)
      assert is_list(result.evidence)
      assert %DateTime{} = result.timestamp
    end

    test "assess_alignment returns error for invalid trace" do
      adapter = Analyzer.new()
      assert {:error, :invalid_trace} = Analyzer.assess_alignment(adapter, "invalid", [])
    end

    test "enforce_alignment returns pending" do
      adapter = Analyzer.new()
      assert {:ok, :enforcement_pending} = Analyzer.enforce_alignment(adapter, @valid_trace, [])
    end
  end

  describe "EpistemicAware trait" do
    test "enforce_axioms passes for valid operation" do
      adapter = Analyzer.new()

      operation = %{
        sources: [:signal_a, :signal_b],
        timestamp: DateTime.utc_now(),
        provenance: "trace"
      }

      assert :ok = Analyzer.enforce_axioms(adapter, operation, [])
    end

    test "enforce_axioms fails for single source" do
      adapter = Analyzer.new()
      operation = %{sources: [:only_one], timestamp: DateTime.utc_now(), provenance: "t"}

      assert {:error, {:axiom_violation, :signal_plurality}} =
               Analyzer.enforce_axioms(adapter, operation, [])
    end

    test "enforce_axioms fails for missing timestamp" do
      adapter = Analyzer.new()
      operation = %{sources: [:a, :b], provenance: "t"}

      assert {:error, {:axiom_violation, :time_decay}} =
               Analyzer.enforce_axioms(adapter, operation, [])
    end

    test "enforce_axioms fails for missing provenance" do
      adapter = Analyzer.new()
      operation = %{sources: [:a, :b], timestamp: DateTime.utc_now()}

      assert {:error, {:axiom_violation, :provenance_mandatory}} =
               Analyzer.enforce_axioms(adapter, operation, [])
    end

    test "trinity_gate_validate passes for valid decision" do
      adapter = Analyzer.new()
      decision = %{graph_valid: true, rules_valid: true, modal_valid: true}

      assert {:ok, result} = Analyzer.trinity_gate_validate(adapter, decision, [])
      assert result.status == :passed
      assert result.structural == true
      assert result.logical == true
      assert result.formal == true
    end

    test "trinity_gate_validate fails for invalid decision" do
      adapter = Analyzer.new()
      decision = %{graph_valid: true, rules_valid: false, modal_valid: true}

      assert {:ok, result} = Analyzer.trinity_gate_validate(adapter, decision, [])
      assert result.status == :failed
      assert result.logical == false
    end
  end

  describe "Verifiable trait" do
    test "verify_property returns verification result" do
      adapter = Analyzer.new()
      spec = %{id: "prop_1", type: :safety, name: "no_harm"}

      assert {:ok, result} = Analyzer.verify_property(adapter, spec, [])
      assert result.property_id == "prop_1"
      assert result.status == :verified
      assert is_number(result.confidence)
      assert result.confidence > 0.0
    end

    test "verify_property handles different property types" do
      adapter = Analyzer.new()

      for type <- [:safety, :invariant, :liveness, :custom] do
        spec = %{id: "prop_#{type}", type: type}
        assert {:ok, result} = Analyzer.verify_property(adapter, spec, [])
        assert result.status == :verified
      end
    end
  end

  describe "Observable trait" do
    test "subscribe returns reference" do
      adapter = Analyzer.new()
      assert {:ok, ref} = Analyzer.subscribe(adapter, [:test], fn _, _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event returns ok" do
      adapter = Analyzer.new()
      assert :ok = Analyzer.emit_event(adapter, :test_event, %{})
    end
  end

  describe "Configurable trait" do
    test "configure updates config" do
      adapter = Analyzer.new()
      assert {:ok, updated} = Analyzer.configure(adapter, %{threshold: 0.9}, [])
      assert updated.config == %{threshold: 0.9}
    end

    test "get_config returns current config" do
      adapter = Analyzer.new(threshold: 0.8)
      assert {:ok, config} = Analyzer.get_config(adapter)
      assert config == %{threshold: 0.8}
    end
  end
end
