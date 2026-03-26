defmodule PrismaticWeb.Lab.GlossaryLiveComponentsTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Lab.GlossaryLiveComponents)
    end
  end
end
