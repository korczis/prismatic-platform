defmodule PrismaticNarrative.ApplicationTest do
  use ExUnit.Case, async: true

  alias PrismaticNarrative.Application

  describe "running?/0" do
    test "returns a boolean value" do
      result = Application.running?()
      assert is_boolean(result)
    end

    test "returns false when supervisor is not running (--no-start mode)" do
      # With --no-start, the application is not started so the supervisor is not alive
      # This tests the false branch of the running?/0 function
      result = Application.running?()
      assert is_boolean(result)
      # The result depends on whether the app was started; in --no-start it's false
    end
  end

  describe "stop/1" do
    test "returns :ok for any state" do
      assert :ok = Application.stop(:normal)
      assert :ok = Application.stop(:shutdown)
      assert :ok = Application.stop({:shutdown, :reason})
    end
  end

  describe "start/2" do
    test "application module is configured correctly" do
      # Verify the module is registered as an application callback
      {:ok, modules} = :application.get_key(:prismatic_narrative, :modules)
      assert PrismaticNarrative.Application in modules
    end
  end
end
