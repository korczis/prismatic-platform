defmodule AppSocialFb.ClientPropertyTest do
  @moduledoc """
  Property-based tests for AppSocialFb.Client.

  Tests Client struct construction and pure functions
  without requiring external services.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias AppSocialFb.Client

  @tag :property
  property "new/1 creates valid client with any string token" do
    check all(access_token <- StreamData.string(:alphanumeric, min_length: 1)) do
      client = Client.new(access_token)
      assert %Client{} = client
      assert client.access_token == access_token
      assert is_binary(client.base_url)
      assert is_integer(client.timeout)
      assert is_integer(client.max_retries)
    end
  end

  @tag :property
  property "new/2 accepts keyword options without crashing" do
    check all(
            access_token <- StreamData.string(:alphanumeric, min_length: 1),
            timeout <- StreamData.positive_integer()
          ) do
      client = Client.new(access_token, timeout: timeout)
      assert %Client{access_token: ^access_token} = client
    end
  end

  @tag :property
  property "next_page/2 returns :no_next_page for maps without paging" do
    check all(access_token <- StreamData.string(:alphanumeric, min_length: 1)) do
      client = Client.new(access_token)
      assert {:error, :no_next_page} = Client.next_page(client, %{})
      assert {:error, :no_next_page} = Client.next_page(client, %{"data" => []})
    end
  end

  @tag :property
  property "client fields are always present after construction" do
    check all(access_token <- StreamData.string(:alphanumeric, min_length: 1)) do
      client = Client.new(access_token)
      assert is_struct(client, Client)
      assert Map.has_key?(client, :access_token)
      assert Map.has_key?(client, :base_url)
      assert Map.has_key?(client, :timeout)
      assert Map.has_key?(client, :max_retries)
    end
  end
end
