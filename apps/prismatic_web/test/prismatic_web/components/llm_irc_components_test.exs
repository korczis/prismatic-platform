defmodule PrismaticWeb.Components.LlmIrcComponentsTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.LlmIrcComponents

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(LlmIrcComponents)
    end
  end
end
