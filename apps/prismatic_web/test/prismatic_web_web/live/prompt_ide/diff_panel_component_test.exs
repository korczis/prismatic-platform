defmodule PrismaticWeb.PromptIde.DiffPanelComponentTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.PromptIde.DiffPanelComponent)
    end
  end
end
