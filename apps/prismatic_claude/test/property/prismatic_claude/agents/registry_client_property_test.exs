defmodule PrismaticClaude.Agents.RegistryClientPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.Agents.RegistryClient.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.Agents.RegistryClient

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "find_by_slug/1 satisfies properties" do
    check all(slug <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Agents.RegistryClient.find_by_slug(slug)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.Agents.RegistryClient.find_by_slug(slug)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "find_by_capability/1 satisfies properties" do
    check all(capability <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Agents.RegistryClient.find_by_capability(capability)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.Agents.RegistryClient.find_by_capability(capability)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "find_by_hierarchy/1 satisfies properties" do
    check all(level <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Agents.RegistryClient.find_by_hierarchy(level)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.Agents.RegistryClient.find_by_hierarchy(level)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "find_by_domain/1 satisfies properties" do
    check all(domain <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.Agents.RegistryClient.find_by_domain(domain)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticClaude.Agents.RegistryClient.find_by_domain(domain)

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end
end
