defmodule PrismaticConversationsTest do
  @moduledoc """
  Tests for the PrismaticConversations public entry point.
  """
  use ExUnit.Case, async: true

  describe "list_providers/0" do
    test "delegates to Providers.Registry.list_providers/0" do
      assert {:ok, providers} = PrismaticConversations.list_providers()
      assert is_list(providers)
    end
  end

  describe "get_provider/1" do
    test "returns {:error, :not_found} for an unregistered provider_id" do
      assert {:error, :not_found} = PrismaticConversations.get_provider("does_not_exist")
    end
  end
end
