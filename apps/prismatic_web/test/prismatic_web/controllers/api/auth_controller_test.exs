defmodule PrismaticWeb.Api.AuthControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Api.AuthController

  describe "module structure" do
    test "exports login/2" do
      assert function_exported?(AuthController, :login, 2)
    end

    test "exports refresh/2" do
      assert function_exported?(AuthController, :refresh, 2)
    end

    test "exports logout/2" do
      assert function_exported?(AuthController, :logout, 2)
    end
  end
end
