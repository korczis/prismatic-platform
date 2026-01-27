defmodule PrismaticDeduction.ClaimTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import StreamData

  doctest PrismaticDeduction.Claim

  alias PrismaticDeduction.Claim

  describe "new/1" do
    test "creates claim with valid attributes" do
      attrs = %{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25
      }

      assert {:ok, %Claim{} = claim} = Claim.new(attrs)
      assert claim.id == "c1"
      assert claim.subject == :alice
      assert claim.predicate == :age
      assert claim.object == 25
      assert claim.polarity == :pos
      assert claim.modality == :asserted
      assert claim.confidence == 1.0
      assert claim.scope == :global
    end

    test "creates claim with custom polarity and modality" do
      attrs = %{
        id: "c2",
        subject: :bob,
        predicate: :alive,
        object: false,
        polarity: :neg,
        modality: :assumed,
        confidence: 0.8,
        scope: {:scenario, "test"}
      }

      assert {:ok, %Claim{} = claim} = Claim.new(attrs)
      assert claim.polarity == :neg
      assert claim.modality == :assumed
      assert claim.confidence == 0.8
      assert claim.scope == {:scenario, "test"}
    end

    test "fails with missing required fields" do
      attrs = %{subject: :alice, predicate: :age}
      assert {:error, :missing_required_fields} = Claim.new(attrs)
    end

    test "fails with invalid confidence" do
      attrs = %{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25,
        confidence: 1.5
      }

      assert {:error, :invalid_confidence} = Claim.new(attrs)
    end

    test "fails with invalid polarity" do
      attrs = %{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25,
        polarity: :invalid
      }

      assert {:error, :invalid_polarity} = Claim.new(attrs)
    end

    test "fails with invalid modality" do
      attrs = %{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25,
        modality: :invalid
      }

      assert {:error, :invalid_modality} = Claim.new(attrs)
    end

    test "fails with non-map attributes" do
      assert {:error, :invalid_attributes} = Claim.new("invalid")
    end
  end

  describe "new!/1" do
    test "creates claim with valid attributes" do
      attrs = %{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25
      }

      assert %Claim{} = claim = Claim.new!(attrs)
      assert claim.id == "c1"
    end

    test "raises with invalid attributes" do
      attrs = %{subject: :alice}

      assert_raise ArgumentError, ~r/Invalid claim/, fn ->
        Claim.new!(attrs)
      end
    end
  end

  describe "negate/1" do
    test "flips positive polarity to negative" do
      claim = %Claim{id: "c1", subject: :alice, predicate: :age, object: 25, polarity: :pos}
      negated = Claim.negate(claim)
      assert negated.polarity == :neg
      # Other fields unchanged
      assert negated.id == "c1"
    end

    test "flips negative polarity to positive" do
      claim = %Claim{id: "c1", subject: :alice, predicate: :age, object: 25, polarity: :neg}
      negated = Claim.negate(claim)
      assert negated.polarity == :pos
    end
  end

  describe "compatible_scope?/2" do
    test "global scope is compatible with any scope" do
      claim1 = %Claim{id: "c1", subject: :a, predicate: :p, object: :o, scope: :global}

      claim2 = %Claim{
        id: "c2",
        subject: :b,
        predicate: :q,
        object: :p,
        scope: {:scenario, "test"}
      }

      assert Claim.compatible_scope?(claim1, claim2)
      assert Claim.compatible_scope?(claim2, claim1)
    end

    test "identical scopes are compatible" do
      scope = {:scenario, "test"}
      claim1 = %Claim{id: "c1", subject: :a, predicate: :p, object: :o, scope: scope}
      claim2 = %Claim{id: "c2", subject: :b, predicate: :q, object: :p, scope: scope}

      assert Claim.compatible_scope?(claim1, claim2)
    end

    test "different non-global scopes are incompatible" do
      claim1 = %Claim{id: "c1", subject: :a, predicate: :p, object: :o, scope: {:scenario, "A"}}
      claim2 = %Claim{id: "c2", subject: :b, predicate: :q, object: :p, scope: {:scenario, "B"}}

      refute Claim.compatible_scope?(claim1, claim2)
    end
  end

  # Property-based tests for robustness
  property "claim creation is deterministic" do
    check all id <- string(:alphanumeric),
              subject <- oneof([:alice, :bob, :test]),
              predicate <- oneof([:age, :name, :prop]),
              object <- oneof([25, "test", true]) do
      attrs1 = %{id: id, subject: subject, predicate: predicate, object: object}
      attrs2 = %{id: id, subject: subject, predicate: predicate, object: object}

      case {Claim.new(attrs1), Claim.new(attrs2)} do
        {{:ok, claim1}, {:ok, claim2}} ->
          claim1 == claim2

        {{:error, reason1}, {:error, reason2}} ->
          reason1 == reason2

        _ ->
          false
      end
    end
  end

  property "negation is reversible" do
    forall polarity <- oneof([:pos, :neg]) do
      claim = %Claim{id: "test", subject: :a, predicate: :p, object: :o, polarity: polarity}
      claim == claim |> Claim.negate() |> Claim.negate()
    end
  end

  # Helper for property tests
  defp binary do
    let s <- utf8() do
      if String.length(s) > 0, do: s, else: "default"
    end
  end

  defp atom do
    oneof([:alice, :bob, :age, :name, :height, :weight, :test])
  end

  defp term do
    oneof([int(), binary(), atom(), bool()])
  end

  defp bool do
    oneof([true, false])
  end
end
