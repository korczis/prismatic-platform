defmodule PrismaticPerimeterWeb.Plugs.ApiAuthTest do
  use ExUnit.Case, async: true

  @moduletag :smoke

  alias PrismaticPerimeterWeb.Plugs.ApiAuth
  alias PrismaticPerimeterWeb.Plugs.ApiAuth.Config

  describe "Config defaults" do
    test "required defaults to true" do
      assert %Config{required: true} = %Config{}
    end

    test "env var names default to PERIMETER_API_KEY / PERIMETER_JWT_SECRET" do
      cfg = %Config{}
      assert cfg.api_key_env == "PERIMETER_API_KEY"
      assert cfg.jwt_secret_env == "PERIMETER_JWT_SECRET"
    end

    test "allow_health defaults to false" do
      assert %Config{allow_health: false} = %Config{}
    end
  end

  describe "init/1" do
    test "returns a Config struct with defaults when no opts given" do
      assert %Config{required: true, allow_health: false} = ApiAuth.init([])
    end

    test "respects required: false override" do
      assert %Config{required: false} = ApiAuth.init(required: false)
    end

    test "respects allow_health: true override" do
      assert %Config{allow_health: true} = ApiAuth.init(allow_health: true)
    end
  end

  describe "plug contract" do
    test "exports call/2 and init/1 (Plug behaviour)" do
      assert function_exported?(ApiAuth, :init, 1)
      assert function_exported?(ApiAuth, :call, 2)
    end
  end
end
