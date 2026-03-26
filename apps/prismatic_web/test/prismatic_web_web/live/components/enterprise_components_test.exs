defmodule PrismaticWeb.EnterpriseComponentsTest do
  @moduledoc false
  use ExUnit.Case, async: true

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.EnterpriseComponents)
    end
  end
end
