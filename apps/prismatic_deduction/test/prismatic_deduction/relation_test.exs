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

  # Simple deterministic tests instead of property-based
  test "relation creation is deterministic" do
    attrs1 = %{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8}
    attrs2 = %{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8}

    {:ok, rel1} = Relation.new(attrs1)
    {:ok, rel2} = Relation.new(attrs2)

    assert rel1 == rel2
  end

  test "inverse of contradicts is symmetric" do
    relation = %Relation{
      from_id: "c1",
      to_id: "c2",
      type: :contradicts,
      weight: 0.8
    }

    inverse = Relation.inverse(relation)
    double_inverse = Relation.inverse(inverse)

    assert relation == double_inverse
  end

  test "weight validation is consistent" do
    # Valid weight
    attrs_valid = %{from_id: "c1", to_id: "c2", type: :implies, weight: 0.5}
    assert {:ok, _relation} = Relation.new(attrs_valid)

    # Invalid weight - too high
    attrs_invalid = %{from_id: "c1", to_id: "c2", type: :implies, weight: 1.5}
    assert {:error, :invalid_weight} = Relation.new(attrs_invalid)

    # Invalid weight - negative
    attrs_negative = %{from_id: "c1", to_id: "c2", type: :implies, weight: -0.1}
    assert {:error, :invalid_weight} = Relation.new(attrs_negative)
  end

end
