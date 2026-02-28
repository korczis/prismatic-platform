defmodule SocialCoreTest do
  use ExUnit.Case
  doctest PrismaticSocialCore

  test "greets the world" do
    assert PrismaticSocialCore.hello() == :world
  end
end
