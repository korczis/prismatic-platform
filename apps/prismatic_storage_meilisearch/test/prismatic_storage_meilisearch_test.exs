defmodule PrismaticStorageMeilisearchTest do
  @moduledoc """
  Tests for PrismaticStorageMeilisearch adapter module.
  """
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticStorageMeilisearch)
  end

  test "implements Storable trait functions" do
    functions = PrismaticStorageMeilisearch.__info__(:functions) |> Enum.map(&elem(&1, 0))
    assert :get in functions
    assert :put in functions
    assert :delete in functions
  end

  test "implements Queryable trait functions" do
    functions = PrismaticStorageMeilisearch.__info__(:functions) |> Enum.map(&elem(&1, 0))
    assert :query in functions
    assert :search in functions
  end

  test "new/1 creates adapter struct" do
    adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:7700", index: "test")
    assert is_map(adapter)
  end
end
