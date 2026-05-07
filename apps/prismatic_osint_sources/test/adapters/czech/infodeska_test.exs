defmodule PrismaticOsintSources.Adapters.Czech.InfoDeskaTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.InfoDeska

  describe "Source behaviour compliance" do
    test "implements search/2" do
      Code.ensure_loaded!(InfoDeska)
      assert {:search, 2} in InfoDeska.__info__(:functions)
    end

    test "implements get_details/2" do
      Code.ensure_loaded!(InfoDeska)
      assert {:get_details, 2} in InfoDeska.__info__(:functions)
    end

    test "implements health_check/0" do
      Code.ensure_loaded!(InfoDeska)
      assert {:health_check, 0} in InfoDeska.__info__(:functions)
    end

    test "implements rate_limit_info/0" do
      Code.ensure_loaded!(InfoDeska)
      assert {:rate_limit_info, 0} in InfoDeska.__info__(:functions)
    end
  end

  describe "rate_limit_info/0" do
    test "returns valid RateLimitStatus struct" do
      info = InfoDeska.rate_limit_info()

      assert %Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert is_float(info.current_usage)
      assert info.current_usage >= 0.0
      assert info.current_usage <= 1.0
      assert info.limit > 0
      assert info.remaining >= 0
    end

    test "reset_at is a DateTime" do
      info = InfoDeska.rate_limit_info()
      assert %DateTime{} = info.reset_at
    end
  end

  describe "search/2 callback signature" do
    test "search accepts query and opts" do
      # Verify the function exists with correct arity
      assert {:search, 2} in InfoDeska.__info__(:functions)
    end

    test "search with default opts has arity 1" do
      assert {:search, 1} in InfoDeska.__info__(:functions)
    end
  end

  describe "get_details/2 callback signature" do
    test "get_details accepts source_id and opts" do
      assert {:get_details, 2} in InfoDeska.__info__(:functions)
    end

    test "get_details with default opts has arity 1" do
      assert {:get_details, 1} in InfoDeska.__info__(:functions)
    end
  end

  describe "module attributes" do
    test "declares @behaviour Source" do
      behaviours =
        InfoDeska.__info__(:attributes) |> Keyword.get_values(:behaviour) |> List.flatten()

      assert PrismaticOsintCore.Behaviours.Source in behaviours
    end
  end
end
