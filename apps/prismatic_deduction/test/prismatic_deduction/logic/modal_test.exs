defmodule PrismaticDeduction.Logic.ModalTest do
  use ExUnit.Case, async: true

  alias PrismaticDeduction.Logic.Modal
  alias PrismaticDeduction.Claim

  setup do
    {:ok, claim} =
      Claim.new(%{
        id: "test_claim",
        subject: :x,
        predicate: :positive,
        object: true
      })

    {:ok, claim: claim}
  end

  describe "necessarily/2" do
    test "creates necessity modal claim", %{claim: claim} do
      modal = Modal.necessarily(claim)

      assert modal.modality_type == :necessity
      assert modal.base_claim == claim
      assert modal.world == :actual
      assert modal.strength == 1.0
      assert modal.agent == nil
    end

    test "accepts custom options", %{claim: claim} do
      modal = Modal.necessarily(claim, world: :w1, strength: 0.8)

      assert modal.world == :w1
      assert modal.strength == 0.8
    end
  end

  describe "possibly/2" do
    test "creates possibility modal claim", %{claim: claim} do
      modal = Modal.possibly(claim)

      assert modal.modality_type == :possibility
      assert modal.base_claim == claim
    end

    test "accepts custom world", %{claim: claim} do
      modal = Modal.possibly(claim, world: :alternate)

      assert modal.world == :alternate
    end
  end

  describe "knows/3" do
    test "creates knowledge modal claim", %{claim: claim} do
      modal = Modal.knows(:agent_1, claim)

      assert modal.modality_type == :knowledge
      assert modal.agent == :agent_1
      assert modal.base_claim == claim
    end

    test "accepts custom options", %{claim: claim} do
      modal = Modal.knows(:agent_1, claim, world: :w2, strength: 0.9)

      assert modal.world == :w2
      assert modal.strength == 0.9
    end
  end

  describe "believes/3" do
    test "creates belief modal claim", %{claim: claim} do
      modal = Modal.believes(:agent_1, claim)

      assert modal.modality_type == :belief
      assert modal.agent == :agent_1
    end
  end

  describe "obligatory/2" do
    test "creates obligation modal claim", %{claim: claim} do
      modal = Modal.obligatory(claim)

      assert modal.modality_type == :obligation
      assert modal.base_claim == claim
    end
  end

  describe "permitted/2" do
    test "creates permission modal claim", %{claim: claim} do
      modal = Modal.permitted(claim)

      assert modal.modality_type == :permission
      assert modal.base_claim == claim
    end
  end

  describe "Kripke frame operations" do
    test "new_kripke_frame/0 creates empty frame" do
      frame = Modal.new_kripke_frame()

      assert MapSet.size(frame.worlds) == 0
      assert frame.accessibility == %{}
      assert frame.valuation == %{}
    end

    test "add_world/2 adds a world to the frame" do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)

      assert MapSet.member?(frame.worlds, :w1)
    end

    test "add_accessibility/3 adds accessibility relation" do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)

      assert Modal.accessible?(frame, :w1, :w2)
      refute Modal.accessible?(frame, :w2, :w1)
    end

    test "set_valuation/4 sets truth value" do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.set_valuation(:w1, "c1", true)

      assert Modal.get_valuation(frame, :w1, "c1") == true
    end

    test "get_valuation/3 returns nil for unknown valuations" do
      frame = Modal.new_kripke_frame()

      assert Modal.get_valuation(frame, :w1, "c1") == nil
    end
  end

  describe "evaluate/2" do
    test "evaluates necessity - true when all accessible worlds satisfy", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w1, :w3)
        |> Modal.set_valuation(:w2, claim.id, true)
        |> Modal.set_valuation(:w3, claim.id, true)

      modal = Modal.necessarily(claim, world: :w1)

      assert Modal.evaluate(modal, frame) == true
    end

    test "evaluates necessity - false when some accessible world fails", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w1, :w3)
        |> Modal.set_valuation(:w2, claim.id, true)
        |> Modal.set_valuation(:w3, claim.id, false)

      modal = Modal.necessarily(claim, world: :w1)

      assert Modal.evaluate(modal, frame) == false
    end

    test "evaluates necessity - vacuously true when no accessible worlds", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)

      modal = Modal.necessarily(claim, world: :w1)

      assert Modal.evaluate(modal, frame) == true
    end

    test "evaluates possibility - true when some accessible world satisfies", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w1, :w3)
        |> Modal.set_valuation(:w2, claim.id, false)
        |> Modal.set_valuation(:w3, claim.id, true)

      modal = Modal.possibly(claim, world: :w1)

      assert Modal.evaluate(modal, frame) == true
    end

    test "evaluates possibility - false when no accessible worlds satisfy", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.set_valuation(:w2, claim.id, false)

      modal = Modal.possibly(claim, world: :w1)

      assert Modal.evaluate(modal, frame) == false
    end

    test "evaluates possibility - false when no accessible worlds", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)

      modal = Modal.possibly(claim, world: :w1)

      assert Modal.evaluate(modal, frame) == false
    end

    test "evaluates knowledge like necessity", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.set_valuation(:w2, claim.id, true)

      modal = Modal.knows(:agent, claim, world: :w1)

      assert Modal.evaluate(modal, frame) == true
    end

    test "evaluates belief like necessity", %{claim: claim} do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.set_valuation(:w2, claim.id, true)

      modal = Modal.believes(:agent, claim, world: :w1)

      assert Modal.evaluate(modal, frame) == true
    end
  end

  describe "satisfies_axiom?/2" do
    test "T axiom - reflexivity" do
      # Frame with reflexive accessibility
      reflexive_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w1)
        |> Modal.add_accessibility(:w2, :w2)

      assert Modal.satisfies_axiom?(reflexive_frame, :T)

      # Frame without reflexivity
      non_reflexive_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)

      refute Modal.satisfies_axiom?(non_reflexive_frame, :T)
    end

    test "D axiom - seriality" do
      # Frame where every world has at least one accessible world
      serial_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w1)

      assert Modal.satisfies_axiom?(serial_frame, :D)

      # Frame with dead-end world
      non_serial_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)

      refute Modal.satisfies_axiom?(non_serial_frame, :D)
    end

    test "4 axiom - transitivity" do
      # Frame with transitive accessibility
      transitive_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w3)
        |> Modal.add_accessibility(:w1, :w3)

      assert Modal.satisfies_axiom?(transitive_frame, :"4")

      # Frame without transitivity
      non_transitive_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w3)

      refute Modal.satisfies_axiom?(non_transitive_frame, :"4")
    end

    test "B axiom - symmetry" do
      # Frame with symmetric accessibility
      symmetric_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w1)

      assert Modal.satisfies_axiom?(symmetric_frame, :B)

      # Frame without symmetry
      asymmetric_frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)

      refute Modal.satisfies_axiom?(asymmetric_frame, :B)
    end

    test "returns false for unknown axiom" do
      frame = Modal.new_kripke_frame()

      refute Modal.satisfies_axiom?(frame, :unknown)
    end
  end

  describe "classify_frame/1" do
    test "classifies K frame (basic with non-reflexive accessibility)" do
      # A frame with a world but no reflexive accessibility
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)

      assert Modal.classify_frame(frame) == :K
    end

    test "classifies T frame (reflexive but not transitive)" do
      # Frame with reflexive accessibility but lacking transitivity
      # w1 -> w1, w2 -> w2, w1 -> w2, w2 -> w3, but NOT w1 -> w3
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_world(:w3)
        |> Modal.add_accessibility(:w1, :w1)
        |> Modal.add_accessibility(:w2, :w2)
        |> Modal.add_accessibility(:w3, :w3)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w3)
        # Missing w1 -> w3 breaks transitivity

      assert Modal.classify_frame(frame) == :T
    end

    test "classifies S4 frame (reflexive + transitive)" do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w1)
        |> Modal.add_accessibility(:w2, :w2)
        |> Modal.add_accessibility(:w1, :w2)

      assert Modal.classify_frame(frame) == :S4
    end

    test "classifies S5 frame (equivalence relation)" do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        # Reflexive
        |> Modal.add_accessibility(:w1, :w1)
        |> Modal.add_accessibility(:w2, :w2)
        # Symmetric
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w1)

      assert Modal.classify_frame(frame) == :S5
    end

    test "classifies D frame (serial)" do
      frame =
        Modal.new_kripke_frame()
        |> Modal.add_world(:w1)
        |> Modal.add_world(:w2)
        |> Modal.add_accessibility(:w1, :w2)
        |> Modal.add_accessibility(:w2, :w1)

      # Serial but not reflexive -> D
      assert Modal.classify_frame(frame) == :D
    end
  end

  describe "to_claim/1" do
    test "converts modal claim to standard claim with metadata", %{claim: claim} do
      modal = Modal.necessarily(claim, world: :w1, strength: 0.9)

      {:ok, converted} = Modal.to_claim(modal)

      assert converted.id == claim.id
      assert converted.meta[:modal_type] == :necessity
      assert converted.meta[:modal_world] == :w1
      assert converted.meta[:modal_strength] == 0.9
    end

    test "preserves original claim metadata", %{claim: _claim} do
      {:ok, claim_with_meta} =
        Claim.new(%{
          id: "c1",
          subject: :x,
          predicate: :p,
          object: 1,
          meta: %{original: true}
        })

      modal = Modal.possibly(claim_with_meta)
      {:ok, converted} = Modal.to_claim(modal)

      assert converted.meta[:original] == true
      assert converted.meta[:modal_type] == :possibility
    end
  end
end
