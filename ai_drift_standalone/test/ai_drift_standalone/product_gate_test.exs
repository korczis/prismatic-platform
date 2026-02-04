defmodule PrismaticKernel.ProductGateTest do
  use ExUnit.Case, async: true

  describe "should_start?/1" do
    test "returns true for :ai_drift" do
      assert PrismaticKernel.ProductGate.should_start?(:ai_drift) == true
    end

    test "returns true for :ai_drift_web" do
      assert PrismaticKernel.ProductGate.should_start?(:ai_drift_web) == true
    end

    test "returns true for any application in standalone mode" do
      # In standalone mode, ProductGate allows everything to start
      assert PrismaticKernel.ProductGate.should_start?(:unknown_app) == true
      assert PrismaticKernel.ProductGate.should_start?(:perimeter) == true
    end
  end

  describe "mode_description/0" do
    test "returns standalone" do
      assert PrismaticKernel.ProductGate.mode_description() == "standalone"
    end
  end

  describe "standalone_mode?/0" do
    test "returns true" do
      assert PrismaticKernel.ProductGate.standalone_mode?() == true
    end
  end
end
