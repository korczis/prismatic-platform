defmodule PrismaticWeb.LlmHubLiveCompleteTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.LlmHubLiveComplete)
    end
  end
end
