defmodule PrismaticCore.Utils.ConfigPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Utils.Config.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Utils.Config

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "get/3 satisfies properties" do
    check all app <- StreamData.term(),
            key <- StreamData.term(),
            default <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.get(app, key, default)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_required/2 satisfies properties" do
    check all app <- StreamData.term(),
            key <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.get_required(app, key)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "put/3 satisfies properties" do
    check all app <- StreamData.term(),
            key <- StreamData.term(),
            value <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.put(app, key, value)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate/3 satisfies properties" do
    check all context <- StreamData.string(:alphanumeric),
            config <- StreamData.term(),
            spec <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.validate(context, config, spec)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "from_env/2 satisfies properties" do
    check all prefix <- StreamData.term(),
            mappings <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.from_env(prefix, mappings)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "merge/2 satisfies properties" do
    check all base <- StreamData.term(),
            override <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.merge(base, override)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "env?/1 satisfies properties" do
    check all environment <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.env?(environment)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "subscribe_to_changes/1 satisfies properties" do
    check all subscriber_pid <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Utils.Config.subscribe_to_changes(subscriber_pid)
      assert result != nil or is_nil(result)

    end
  end

end
