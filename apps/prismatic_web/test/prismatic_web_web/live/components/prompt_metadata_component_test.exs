defmodule PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponentTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponent)
    end
  end
end
