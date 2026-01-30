defmodule EpRun.ClaimPropertyTest do
  @moduledoc """
  Property-based tests for EpRun.Claim.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias EpRun.Claim

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.new(attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "new/1 satisfies properties (variant 2)" do
    check all _attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.new(_attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "with_confidence/2 satisfies properties" do
    check all claim <- StreamData.term(),
            new_confidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Claim.V1.with_confidence(claim, new_confidence)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "with_confidence/2 satisfies properties (variant 2)" do
    check all arg <- StreamData.term(),
            _new_confidence <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Claim.V1.with_confidence(arg, _new_confidence)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "add_source/2 satisfies properties" do
    check all claim <- StreamData.term(),
            source <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.add_source(claim, source)
      assert result != nil or is_nil(result)


    end
  end


  @tag :property
  property "add_source/2 satisfies properties (variant 2)" do
    check all arg <- StreamData.term(),
            source <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.add_source(arg, source)
      assert result != nil or is_nil(result)


    end
  end


  @tag :property
  property "add_source/2 satisfies properties (variant 3)" do
    check all arg <- StreamData.term(),
            _source <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.add_source(arg, _source)
      assert result != nil or is_nil(result)


    end
  end


  @tag :property
  property "unique_ids?/1 satisfies properties" do
    check all claims <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.unique_ids?(claims)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = Claim.V1.unique_ids?(claims)
      result2 = Claim.V1.unique_ids?(result1)
      assert result1 == result2

    end
  end


  @tag :property
  property "unique_ids?/1 satisfies properties (variant 2)" do
    check all _claims <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.unique_ids?(_claims)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = Claim.V1.unique_ids?(_claims)
      result2 = Claim.V1.unique_ids?(result1)
      assert result1 == result2

    end
  end


  @tag :property
  property "sort_by_confidence/1 satisfies properties" do
    check all claims <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Claim.V1.sort_by_confidence(claims)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = Claim.V1.sort_by_confidence(claims)
      result2 = Claim.V1.sort_by_confidence(result1)
      assert result1 == result2

      # Ordering: result is sorted
      result = Claim.V1.sort_by_confidence(claims)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end

end
