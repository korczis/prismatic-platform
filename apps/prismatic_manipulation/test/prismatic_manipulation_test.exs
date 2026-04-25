defmodule PrismaticManipulationTest do
  use ExUnit.Case, async: true

  alias PrismaticManipulation.Core.{Countermeasure, Countermeasures, Taxonomy, Technique}

  doctest PrismaticManipulation

  describe "Taxonomy" do
    test "returns all categories" do
      categories = Taxonomy.categories()
      assert :cognitive in categories
      assert :emotional in categories
      assert :social in categories
      assert :informational in categories
      assert :technical in categories
    end

    test "lists techniques" do
      techniques = Taxonomy.list_techniques()
      assert techniques != []
      assert Enum.all?(techniques, &is_struct(&1, Technique))
    end

    test "filters techniques by category" do
      cognitive = Taxonomy.list_techniques(category: :cognitive)
      assert Enum.all?(cognitive, &(&1.category == :cognitive))
    end

    test "gets technique by id" do
      {:ok, technique} = Taxonomy.get_technique("cognitive.anchoring")
      assert technique.category == :cognitive
      assert technique.subcategory == :anchoring
    end

    test "returns error for unknown technique" do
      assert {:error, :not_found} = Taxonomy.get_technique("unknown.technique")
    end
  end

  describe "Technique" do
    test "creates technique with required fields" do
      technique =
        Technique.new(
          id: "test.technique",
          name: "Test Technique",
          category: :cognitive,
          subcategory: :test,
          description: "A test technique",
          severity: :medium
        )

      assert technique.id == "test.technique"
      assert technique.category == :cognitive
    end

    test "checks variant authorization" do
      technique =
        Technique.new(
          id: "test.technique",
          name: "Test",
          category: :cognitive,
          subcategory: :test,
          description: "Test",
          severity: :low,
          variant_authorization: [:white, :gray]
        )

      assert Technique.authorized_for?(technique, :white)
      assert Technique.authorized_for?(technique, :gray)
      refute Technique.authorized_for?(technique, :black)
    end
  end

  describe "Countermeasures" do
    test "lists all countermeasures" do
      cms = Countermeasures.all()
      assert cms != []
      assert Enum.all?(cms, &is_struct(&1, Countermeasure))
    end

    test "gets countermeasures for technique" do
      cms = Countermeasures.for_technique("emotional.urgency")
      assert cms != []
    end

    test "gets countermeasure by id" do
      {:ok, cm} = Countermeasures.get("cm_pause_reflect")
      assert cm.name == "Pause and Reflect"
    end
  end
end

defmodule PrismaticManipulation.DIL.EnvelopeTest do
  use ExUnit.Case, async: true

  alias PrismaticManipulation.DIL.Envelope

  describe "wrap/3" do
    test "creates valid envelope for detection result" do
      result = %{
        detected: true,
        confidence: 0.8,
        uncertainty: 0.15
      }

      context = %{variant: :white}

      {:ok, envelope} = Envelope.wrap(result, :manipulation_detected, context)

      assert envelope.decision_type == :manipulation_detected
      assert envelope.confidence == 0.8
      assert envelope.uncertainty == 0.15
      assert envelope.metadata.subsystem == :manipulation
    end

    test "rejects invalid decision type" do
      result = %{confidence: 0.5}
      context = %{}

      assert {:error, {:invalid_decision_type, :invalid}} =
               Envelope.wrap(result, :invalid, context)
    end

    test "applies epistemic cap" do
      result = %{
        confidence: 0.9,
        # Would exceed cap
        uncertainty: 0.5
      }

      context = %{}

      {:ok, envelope} = Envelope.wrap(result, :manipulation_detected, context)

      # Should be scaled to maintain c + u <= 1.0
      assert envelope.confidence + envelope.uncertainty <= 1.0
    end
  end

  describe "validate/1" do
    test "validates correct envelope" do
      {:ok, envelope} = Envelope.wrap(%{confidence: 0.5, uncertainty: 0.3}, :no_manipulation, %{})
      {:ok, validated} = Envelope.validate(envelope)

      assert validated.validated_at != nil
    end

    test "rejects envelope with confidence out of bounds" do
      envelope = %{
        id: "test",
        decision_type: :no_manipulation,
        # Invalid
        confidence: 1.5,
        uncertainty: 0.3,
        source: "test",
        payload: %{},
        evidence: %{},
        created_at: DateTime.utc_now(),
        sealed: false,
        metadata: %{}
      }

      {:error, violations} = Envelope.validate(envelope)
      assert Enum.any?(violations, fn {id, _} -> id == :i1 end)
    end
  end

  describe "seal/1" do
    test "seals envelope" do
      {:ok, envelope} = Envelope.wrap(%{confidence: 0.5}, :no_manipulation, %{})
      {:ok, sealed} = Envelope.seal(envelope)

      assert sealed.sealed == true
      assert sealed.published_at != nil
    end

    test "rejects already sealed envelope" do
      {:ok, envelope} = Envelope.wrap(%{confidence: 0.5}, :no_manipulation, %{})
      {:ok, sealed} = Envelope.seal(envelope)

      assert {:error, :already_sealed} = Envelope.seal(sealed)
    end
  end
end
