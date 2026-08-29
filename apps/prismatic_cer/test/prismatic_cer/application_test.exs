defmodule PrismaticCer.ApplicationTest do
  @moduledoc """
  Guards the product-isolation decision in `PrismaticCer.Application`.

  `should_start?/0` decides whether the CER supervision tree comes up or is
  replaced by an empty one. Its fallback branch used to enumerate product modes
  that cannot occur — `"ai_drift"` and `"sparkline"` — long after both
  applications were retired. These tests pin the decision to the product
  vocabulary `PrismaticKernel.ProductGate` actually declares, so a mode that no
  longer exists cannot quietly reappear here.
  """

  use ExUnit.Case, async: true

  @moduletag :unit

  describe "product vocabulary" do
    test "ProductGate declares exactly the products the fallback may branch on" do
      # The fallback in should_start?/0 mirrors this vocabulary. If a product is
      # added or removed, that branch has to move with it — which is precisely
      # what did not happen when sparkline and ai_drift were retired.
      {:ok, types} = Code.Typespec.fetch_types(PrismaticKernel.ProductGate)

      definition =
        Enum.find_value(types, fn
          {:type, {:product, def, _args}} -> def
          _ -> nil
        end)

      assert definition, "PrismaticKernel.ProductGate must declare a product/0 type"

      # The AST is inspected rather than rendered: Code.Typespec.type_to_quoted/1
      # takes the whole {name, definition, args} tuple, and reaching for a prettier
      # rendering is not worth the coupling. The atoms are what matter.
      rendered = inspect(definition)

      assert rendered =~ ":perimeter"
      assert rendered =~ ":prismatic_web"

      refute rendered =~ "sparkline",
             "sparkline is retired and must not reappear in the product vocabulary"

      refute rendered =~ "ai_drift",
             "ai_drift is retired and must not reappear in the product vocabulary"
    end

    test "the application source branches on no retired product mode" do
      source =
        [__DIR__, "..", "..", "lib", "prismatic_cer", "application.ex"]
        |> Path.join()
        |> Path.expand()
        |> File.read!()

      refute source =~ ~s("sparkline"),
             "should_start?/0 must not branch on the retired sparkline product mode"

      refute source =~ ~s("ai_drift"),
             "should_start?/0 must not branch on the retired ai_drift product mode"

      assert source =~ ~s("perimeter"),
             "the perimeter product mode is still real and must still be handled"
    end
  end

  describe "start/2 contract" do
    test "the application module implements the Application behaviour" do
      assert Code.ensure_loaded?(PrismaticCer.Application)
      assert function_exported?(PrismaticCer.Application, :start, 2)
    end
  end
end
