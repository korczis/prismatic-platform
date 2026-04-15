defmodule Mix.Tasks.Dd.RuntimePipelineTest do
  @moduledoc """
  TACH structural compliance tests for `Mix.Tasks.Dd.RuntimePipeline`.

  These tests verify that the Mix task module is compiled, exports the
  expected callback, and carries documentation — guaranteeing that the
  runtime pipeline entry point remains addressable from the CLI.
  """

  use ExUnit.Case, async: true

  @target Mix.Tasks.Dd.RuntimePipeline

  describe "module structure" do
    test "module is loaded" do
      assert Code.ensure_loaded?(@target)
    end

    test "run/1 is exported" do
      assert function_exported?(@target, :run, 1)
    end

    test "module has @moduledoc" do
      {:docs_v1, _, _, _, moduledoc, _, _} = Code.fetch_docs(@target)
      assert moduledoc != :none
      assert moduledoc != :hidden
    end

    test "module implements Mix.Task behaviour" do
      behaviours =
        @target.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Mix.Task in behaviours
    end
  end
end
