defmodule PrismaticWeb.API.V1.DdRuntimePipelineControllerTest do
  @moduledoc """
  TACH structural compliance tests for
  `PrismaticWeb.API.V1.DdRuntimePipelineController`.

  Verifies the controller module is loaded and exposes the `runtime/2`
  action required by the POST /api/v1/dd/decisions/runtime route.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.API.V1.DdRuntimePipelineController

  describe "module structure" do
    test "controller module is loaded" do
      assert Code.ensure_loaded?(DdRuntimePipelineController)
    end

    test "runtime/2 action is exported" do
      assert function_exported?(DdRuntimePipelineController, :runtime, 2)
    end

    test "controller uses Phoenix.Controller behaviour" do
      behaviours =
        DdRuntimePipelineController.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Plug in behaviours or Phoenix.Controller in behaviours or
               Enum.any?(behaviours, &(&1 == Phoenix.Controller))
    end

    test "module has @moduledoc" do
      {:docs_v1, _, _, _, moduledoc, _, _} = Code.fetch_docs(DdRuntimePipelineController)
      assert moduledoc != :none
      assert moduledoc != :hidden
    end
  end
end
