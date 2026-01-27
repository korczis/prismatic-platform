defmodule PrismaticDeduction.RelationTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import StreamData

  doctest PrismaticDeduction.Relation

  alias PrismaticDeduction.Relation

  describe "new/1" do
    test "creates relation with valid attributes" do
      attrs = %{
        from_id: "c1",
        to_id: "c2",
        type: :implies
      }

      assert {:ok, %Relation{} = relation} = Relation.new(attrs)
      assert relation.from_id == "c1"
      assert relation.to_id == "c2"
      assert relation.type == :implies
      assert relation.weight == 1.0
      assert relation.meta == %{}
    end

    test "creates relation with custom weight and metadata" do
      attrs = %{
        from_id: "c1",
        to_id: "c2",
        type: :requires,
        weight: 0.7,
        meta: %{source: "test"}
      }

      assert {:ok, %Relation{} = relation} = Relation.new(attrs)
      assert relation.weight == 0.7
      assert relation.meta == %{source: "test"}
    end

    test "fails with missing required fields" do
      attrs = %{from_id: "c1", type: :implies}
      assert {:error, :missing_required_fields} = Relation.new(attrs)
    end

    test "fails with invalid relation type" do
      attrs = %{
        from_id: "c1",
        to_id: "c2",
        type: :invalid
      }

      assert {:error, :invalid_relation_type} = Relation.new(attrs)
    end

    test "fails with invalid weight" do
      attrs = %{
        from_id: "c1",
        to_id: "c2",
        type: :implies,
        weight: 1.5
      }

      assert {:error, :invalid_weight} = Relation.new(attrs)
    end

    test "fails with self-referential relation" do
      attrs = %{
        from_id: "c1",
        to_id: "c1",
        type: :implies
      }

      assert {:error, :self_referential} = Relation.new(attrs)
    end

    test "fails with non-map attributes" do
      assert {:error, :invalid_attributes} = Relation.new("invalid")
    end
  end

  describe "new!/1" do
    test "creates relation with valid attributes" do
      attrs = %{
        from_id: "c1",
        to_id: "c2",
        type: :implies
      }

      assert %Relation{} = relation = Relation.new!(attrs)
      assert relation.from_id == "c1"
    end

    test "raises with invalid attributes" do
      attrs = %{from_id: "c1"}

      assert_raise ArgumentError, ~r/Invalid relation/, fn ->
        Relation.new!(attrs)
      end
    end
  end

  describe "inverse/1" do
    test "returns inverse for contradicts relation" do
      relation = %Relation{
        from_id: "c1",
        to_id: "c2",
        type: :contradicts,
        weight: 0.8
      }

      inverse = Relation.inverse(relation)

      assert inverse.from_id == "c2"
      assert inverse.to_id == "c1"
      assert inverse.type == :contradicts
      assert inverse.weight == 0.8
    end

    test "returns nil for non-symmetric relations" do
      relation = %Relation{from_id: "c1", to_id: "c2", type: :implies}
      assert Relation.inverse(relation) == nil

      relation = %Relation{from_id: "c1", to_id: "c2", type: :requires}
      assert Relation.inverse(relation) == nil

      relation = %Relation{from_id: "c1", to_id: "c2", type: :supports}
      assert Relation.inverse(relation) == nil
    end
  end

  describe "symmetric?/1" do
    test "contradicts is symmetric" do
      assert Relation.symmetric?(:contradicts)
    end

    test "other relation types are not symmetric" do
      refute Relation.symmetric?(:implies)
      refute Relation.symmetric?(:requires)
      refute Relation.symmetric?(:supports)
    end
  end

  describe "strong_enough?/2" do
    test "returns true when weight meets threshold" do
      relation = %Relation{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8}

      assert Relation.strong_enough?(relation, min_weight: 0.5)
      assert Relation.strong_enough?(relation, min_weight: 0.8)
    end

    test "returns false when weight below threshold" do
      relation = %Relation{from_id: "c1", to_id: "c2", type: :implies, weight: 0.3}

      refute Relation.strong_enough?(relation, min_weight: 0.5)
    end

    test "uses default threshold when not specified" do
      relation = %Relation{from_id: "c1", to_id: "c2", type: :implies, weight: 0.6}
      assert Relation.strong_enough?(relation, [])

      relation = %Relation{from_id: "c1", to_id: "c2", type: :implies, weight: 0.3}
      refute Relation.strong_enough?(relation, [])
    end
  end

  # Property-based tests
  property "relation creation is deterministic" do
    forall {from_id, to_id, type, weight} <- {binary(), binary(), relation_type(), weight()} do
      implies(from_id != to_id, fn ->
        attrs1 = %{from_id: from_id, to_id: to_id, type: type, weight: weight}
        attrs2 = %{from_id: from_id, to_id: to_id, type: type, weight: weight}

        case {Relation.new(attrs1), Relation.new(attrs2)} do
          {{:ok, rel1}, {:ok, rel2}} ->
            rel1 == rel2

          {{:error, reason1}, {:error, reason2}} ->
            reason1 == reason2

          _ ->
            false
        end
      end)
    end
  end

  property "inverse of contradicts is symmetric" do
    forall {from_id, to_id, weight} <- {binary(), binary(), weight()} do
      implies(from_id != to_id, fn ->
        relation = %Relation{
          from_id: from_id,
          to_id: to_id,
          type: :contradicts,
          weight: weight
        }

        inverse = Relation.inverse(relation)
        double_inverse = Relation.inverse(inverse)

        relation == double_inverse
      end)
    end
  end

  property "weight validation is consistent" do
    forall weight <- float() do
      valid = weight >= 0.0 and weight <= 1.0

      attrs = %{from_id: "c1", to_id: "c2", type: :implies, weight: weight}

      case Relation.new(attrs) do
        {:ok, _relation} -> valid
        {:error, :invalid_weight} -> not valid
        # Other validation errors
        {:error, _other} -> true
      end
    end
  end

  # Helper generators for property tests
  defp binary do
    let s <- utf8() do
      if String.length(s) > 0, do: s, else: "default"
    end
  end

  defp relation_type do
    oneof([:implies, :contradicts, :requires, :supports])
  end

  defp weight do
    oneof([
      0.0,
      0.5,
      1.0,
      choose(0, 100) |> map(&(&1 / 100))
    ])
  end

  defp implies(condition, property) do
    if condition, do: property.(), else: true
  end
end
