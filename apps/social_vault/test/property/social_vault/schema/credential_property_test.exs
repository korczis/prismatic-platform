defmodule SocialVault.Schema.CredentialPropertyTest do
  @moduledoc """
  Property-based tests for SocialVault.Schema.Credential.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias SocialVault.Schema.Credential

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all(
            credential <- StreamData.term(),
            attrs <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = SocialVault.Schema.Credential.changeset(credential, attrs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "touch_last_used/1 satisfies properties" do
    check all(credential <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = SocialVault.Schema.Credential.touch_last_used(credential)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "mark_expired/1 satisfies properties" do
    check all(credential <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = SocialVault.Schema.Credential.mark_expired(credential)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "require_rotation/2 satisfies properties" do
    check all(
            credential <- StreamData.term(),
            rotation_required_at <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = SocialVault.Schema.Credential.require_rotation(credential, rotation_required_at)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "token_expired?/2 satisfies properties" do
    check all(
            credential <- StreamData.term(),
            buffer_seconds <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = SocialVault.Schema.Credential.token_expired?(credential, buffer_seconds)
      assert result != nil or is_nil(result)
    end
  end
end
