defmodule PrismaticDeduction.Property.ClaimPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticDeduction.Claim using StreamData.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDeduction.Claim

  # Generators
  def claim_id_gen do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 50)
    |> StreamData.map(fn s -> "claim_#{s}" end)
  end

  def subject_gen do
    StreamData.one_of([
      StreamData.atom(:alphanumeric),
      StreamData.string(:alphanumeric, min_length: 1, max_length: 20)
    ])
  end

  def predicate_gen do
    StreamData.atom(:alphanumeric)
  end

  def object_gen do
    StreamData.one_of([
      StreamData.integer(),
      StreamData.float(),
      StreamData.string(:alphanumeric, min_length: 1, max_length: 20),
      StreamData.atom(:alphanumeric),
      StreamData.boolean()
    ])
  end

  def confidence_gen do
    StreamData.float(min: 0.0, max: 1.0)
  end

  def polarity_gen do
    StreamData.member_of([:pos, :neg])
  end

  def modality_gen do
    StreamData.member_of([:asserted, :assumed, :hypothetical, :counterfactual])
  end

  def valid_claim_attrs_gen do
    StreamData.fixed_map(%{
      id: claim_id_gen(),
      subject: subject_gen(),
      predicate: predicate_gen(),
      object: object_gen(),
      confidence: confidence_gen(),
      polarity: polarity_gen(),
      modality: modality_gen()
    })
  end

  describe "Claim.new/1 properties" do
    property "always succeeds with valid attributes" do
      check all(attrs <- valid_claim_attrs_gen()) do
        assert {:ok, claim} = Claim.new(attrs)
        assert claim.id == attrs.id
        assert claim.subject == attrs.subject
        assert claim.predicate == attrs.predicate
      end
    end

    property "preserves all provided fields" do
      check all(attrs <- valid_claim_attrs_gen()) do
        {:ok, claim} = Claim.new(attrs)

        assert claim.confidence == attrs.confidence
        assert claim.polarity == attrs.polarity
        assert claim.modality == attrs.modality
      end
    end

    property "defaults polarity to :pos when not provided" do
      check all(
              id <- claim_id_gen(),
              subject <- subject_gen(),
              predicate <- predicate_gen(),
              object <- object_gen()
            ) do
        attrs = %{id: id, subject: subject, predicate: predicate, object: object}
        {:ok, claim} = Claim.new(attrs)

        assert claim.polarity == :pos
      end
    end

    property "defaults confidence to 1.0 when not provided" do
      check all(
              id <- claim_id_gen(),
              subject <- subject_gen(),
              predicate <- predicate_gen(),
              object <- object_gen()
            ) do
        attrs = %{id: id, subject: subject, predicate: predicate, object: object}
        {:ok, claim} = Claim.new(attrs)

        assert claim.confidence == 1.0
      end
    end

    property "rejects invalid confidence values" do
      check all(
              id <- claim_id_gen(),
              subject <- subject_gen(),
              predicate <- predicate_gen(),
              object <- object_gen(),
              bad_confidence <-
                StreamData.one_of([
                  StreamData.float(min: 1.001, max: 100.0),
                  StreamData.float(min: -100.0, max: -0.001)
                ])
            ) do
        attrs = %{
          id: id,
          subject: subject,
          predicate: predicate,
          object: object,
          confidence: bad_confidence
        }

        assert {:error, :invalid_confidence} = Claim.new(attrs)
      end
    end
  end

  describe "Claim.negate/1 properties" do
    property "negation is involutive (double negation returns original polarity)" do
      check all(attrs <- valid_claim_attrs_gen()) do
        {:ok, claim} = Claim.new(attrs)
        original_polarity = claim.polarity

        negated = Claim.negate(claim)
        double_negated = Claim.negate(negated)

        assert double_negated.polarity == original_polarity
      end
    end

    property "negation flips polarity" do
      check all(attrs <- valid_claim_attrs_gen()) do
        {:ok, claim} = Claim.new(attrs)
        negated = Claim.negate(claim)

        case claim.polarity do
          :pos -> assert negated.polarity == :neg
          :neg -> assert negated.polarity == :pos
        end
      end
    end

    property "negation preserves other fields" do
      check all(attrs <- valid_claim_attrs_gen()) do
        {:ok, claim} = Claim.new(attrs)
        negated = Claim.negate(claim)

        assert negated.id == claim.id
        assert negated.subject == claim.subject
        assert negated.predicate == claim.predicate
        assert negated.object == claim.object
        assert negated.confidence == claim.confidence
      end
    end
  end

  describe "Claim.compatible_scope?/2 properties" do
    property "global scope is compatible with any scope" do
      check all(
              attrs1 <- valid_claim_attrs_gen(),
              attrs2 <- valid_claim_attrs_gen()
            ) do
        {:ok, global_claim} = Claim.new(Map.put(attrs1, :scope, :global))
        {:ok, any_claim} = Claim.new(attrs2)

        assert Claim.compatible_scope?(global_claim, any_claim)
        assert Claim.compatible_scope?(any_claim, global_claim)
      end
    end

    property "same scope is always compatible" do
      check all(
              attrs1 <- valid_claim_attrs_gen(),
              attrs2 <- valid_claim_attrs_gen(),
              scope <- StreamData.atom(:alphanumeric)
            ) do
        {:ok, claim1} = Claim.new(Map.put(attrs1, :scope, scope))
        {:ok, claim2} = Claim.new(Map.put(attrs2, :scope, scope))

        assert Claim.compatible_scope?(claim1, claim2)
      end
    end

    property "compatibility is symmetric for same scopes" do
      check all(
              attrs1 <- valid_claim_attrs_gen(),
              attrs2 <- valid_claim_attrs_gen()
            ) do
        {:ok, claim1} = Claim.new(attrs1)
        {:ok, claim2} = Claim.new(Map.put(attrs2, :scope, attrs1[:scope] || :global))

        # If c1 compatible with c2, then c2 compatible with c1
        assert Claim.compatible_scope?(claim1, claim2) == Claim.compatible_scope?(claim2, claim1)
      end
    end
  end
end
