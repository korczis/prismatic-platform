defmodule PrismaticFlatzone.Client.HttpBehaviourTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Client.HttpBehaviour

  describe "impl/0" do
    test "returns configured http_client module" do
      Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
      assert HttpBehaviour.impl() == PrismaticFlatzone.Client.HttpMock
    end

    test "falls back to HttpDefault when nothing configured" do
      Application.delete_env(:prismatic_flatzone, :http_client)
      assert HttpBehaviour.impl() == PrismaticFlatzone.Client.HttpDefault
    after
      Application.put_env(:prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock)
    end
  end
end
