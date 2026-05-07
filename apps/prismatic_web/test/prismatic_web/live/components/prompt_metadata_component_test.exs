# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponentTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponent)
    end
  end
end
