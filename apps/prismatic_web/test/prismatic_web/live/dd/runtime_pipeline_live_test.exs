defmodule PrismaticWeb.DD.RuntimePipelineLiveTest do
  @moduledoc """
  TACH structural compliance tests for
  `PrismaticWeb.DD.RuntimePipelineLive`.

  Verifies the LiveView module is loaded and exports the core LiveView
  callbacks (`mount/3` and `render/1`).
  """

  use ExUnit.Case, async: true

  @target PrismaticWeb.DD.RuntimePipelineLive

  describe "module structure" do
    test "LiveView module is loaded" do
      assert Code.ensure_loaded?(@target)
    end

    test "mount/3 is exported" do
      assert function_exported?(@target, :mount, 3)
    end

    test "render/1 is exported" do
      assert function_exported?(@target, :render, 1)
    end

    test "module has @moduledoc" do
      {:docs_v1, _, _, _, moduledoc, _, _} = Code.fetch_docs(@target)
      assert moduledoc != :none
      assert moduledoc != :hidden
    end
  end
end
