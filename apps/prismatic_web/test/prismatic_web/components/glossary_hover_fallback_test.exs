defmodule PrismaticWeb.Components.GlossaryHoverFallbackTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Components.GlossaryHoverFallback

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(GlossaryHoverFallback)
    end
  end
end
