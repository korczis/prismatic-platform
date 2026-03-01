defmodule AppSocialFb.ClientTest do
  use ExUnit.Case, async: true

  alias AppSocialFb.Client

  test "new/1 creates a client struct" do
    client = Client.new("test_token")
    assert %Client{access_token: "test_token"} = client
  end

  test "new/1 with options" do
    client = Client.new("test_token", timeout: 5_000)
    assert %Client{access_token: "test_token"} = client
  end
end
