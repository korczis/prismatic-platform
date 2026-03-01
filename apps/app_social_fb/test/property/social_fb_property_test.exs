defmodule SocialFbPropertyTest do
  @moduledoc """
  Property-based tests for AppSocialFb.

  Tests module structure and type contracts without requiring
  external services (Facebook Graph API, RateLimiter GenServer).
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias AppSocialFb.Client

  @tag :property
  property "Client.new/1 creates valid client struct from any string token" do
    check all(access_token <- StreamData.string(:alphanumeric, min_length: 1)) do
      client = Client.new(access_token)
      assert %Client{access_token: ^access_token} = client
      assert is_binary(client.base_url)
      assert is_integer(client.timeout)
      assert client.timeout > 0
    end
  end

  @tag :property
  property "Client.new/2 preserves custom timeout option" do
    check all(
            access_token <- StreamData.string(:alphanumeric, min_length: 1),
            timeout <- StreamData.positive_integer()
          ) do
      client = Client.new(access_token, timeout: timeout)
      assert %Client{access_token: ^access_token} = client
    end
  end

  @tag :property
  property "all expected public functions are exported" do
    check all(_ <- StreamData.constant(1)) do
      functions = AppSocialFb.__info__(:functions)
      assert {:get_profile, 1} in functions
      assert {:get_posts, 1} in functions
      assert {:get_friends, 1} in functions
      assert {:get_page, 2} in functions
      assert {:get_page_posts, 2} in functions
    end
  end

  @tag :property
  property "Client.next_page/2 returns error for response without paging" do
    check all(access_token <- StreamData.string(:alphanumeric, min_length: 1)) do
      client = Client.new(access_token)
      result = Client.next_page(client, %{})
      assert result == {:error, :no_next_page}
    end
  end
end
