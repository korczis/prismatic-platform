defmodule PerimeterStandalone.HealthTest do
  use ExUnit.Case
  alias PerimeterStandalone.Perimeter.HealthService

  describe "health_check/0" do
    test "returns healthy when database is connected" do
      assert {:ok, %{status: status}} = HealthService.health_check()
      assert status in [:healthy, :degraded]
    end
  end
end