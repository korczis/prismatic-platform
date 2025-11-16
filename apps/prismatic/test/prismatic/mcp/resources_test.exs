defmodule Prismatic.MCP.ResourcesTest do
  use ExUnit.Case, async: true
  doctest Prismatic.MCP.Resources

  alias Prismatic.MCP.Resources

  describe "list_resources/1" do
    test "lists all resources by default" do
      resources = Resources.list_resources()

      assert is_list(resources)
      assert length(resources) > 0

      # Check structure of first resource
      first = List.first(resources)
      assert Map.has_key?(first, :uri)
      assert Map.has_key?(first, :name)
      assert Map.has_key?(first, :mimeType)
    end

    test "filters by file scheme" do
      resources = Resources.list_resources(scheme: "file")

      assert is_list(resources)

      Enum.each(resources, fn resource ->
        assert String.starts_with?(resource.uri, "file://")
      end)
    end

    test "filters by config scheme" do
      resources = Resources.list_resources(scheme: "config")

      assert is_list(resources)

      Enum.each(resources, fn resource ->
        assert String.starts_with?(resource.uri, "config://")
      end)
    end

    test "respects limit parameter" do
      resources = Resources.list_resources(limit: 2)

      assert length(resources) <= 2
    end
  end

  describe "read_resource/1" do
    test "reads config resource successfully" do
      {:ok, content} = Resources.read_resource("config://mcp")

      assert Map.has_key?(content, :uri)
      assert Map.has_key?(content, :mimeType)
      assert Map.has_key?(content, :text)
      assert content.uri == "config://mcp"
      assert content.mimeType == "application/json"
    end

    test "returns error for invalid URI scheme" do
      result = Resources.read_resource("invalid://resource")

      assert {:error, :invalid_uri_scheme} = result
    end

    test "returns error for non-existent file" do
      result = Resources.read_resource("file://nonexistent.txt")

      assert {:error, _} = result
    end

    test "returns error for cache when cache not available" do
      result = Resources.read_resource("cache://nonexistent")

      # Either not found or cache not available
      assert {:error, _} = result
    end
  end
end
