defmodule AiDriftStandalone.HealthControllerTest do
  use ExUnit.Case

  describe "health controller" do
    test "health controller module is available and has required functions" do
      assert {:module, AiDriftWeb.HealthController} =
               Code.ensure_loaded(AiDriftWeb.HealthController)

      functions = AiDriftWeb.HealthController.__info__(:functions)
      assert {:index, 2} in functions
      assert {:detailed, 2} in functions
    end
  end
end
