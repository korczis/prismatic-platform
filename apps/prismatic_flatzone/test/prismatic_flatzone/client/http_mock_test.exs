defmodule PrismaticFlatzone.Client.HttpMockTest do
  use ExUnit.Case, async: false

  alias PrismaticFlatzone.Client.HttpMock

  setup do
    on_exit(fn -> Process.delete(:flatzone_mock_mode) end)
    :ok
  end

  describe "post_graphql/3 routing" do
    test "ReportStructure returns structured fixture" do
      query = "query ReportStructure { ... }"

      assert {:ok, %{"report" => %{"id" => "rep-1"}}} =
               HttpMock.post_graphql(query, %{"id" => "rep-1"})
    end

    test "ReportResults returns last run with components" do
      query = "query ReportResults { ... }"

      assert {:ok, %{"report" => %{"lastRun" => %{"results" => [_]}}}} =
               HttpMock.post_graphql(query, %{"id" => "rep-1", "componentIds" => ["c1"]})
    end

    test "Login returns mock JWT" do
      query = "mutation Login { ... }"

      assert {:ok, %{"login" => %{"token" => token}}} =
               HttpMock.post_graphql(query, %{
                 "usernameOrEmail" => "u@e.com",
                 "password" => "pw"
               })

      assert String.contains?(token, "mock-jwt-for-")
    end

    test "RefreshAuthToken returns refreshed JWT pair" do
      query = "mutation RefreshAuthToken { ... }"

      assert {:ok, %{"refreshAuthToken" => %{"token" => "mock-jwt-refreshed"}}} =
               HttpMock.post_graphql(query, %{"refreshToken" => "old"})
    end

    test "HealthCheck returns __schema introspection" do
      query = "query HealthCheck { ... }"

      assert {:ok, %{"__schema" => %{"queryType" => %{"name" => "Query"}}}} =
               HttpMock.post_graphql(query, %{})
    end

    test "unknown operation returns error" do
      assert {:error, {:unknown_operation, "Foo"}} =
               HttpMock.post_graphql("query Foo { ... }", %{})
    end
  end

  describe "error injection via process dict" do
    test ":error mode returns mock_error" do
      Process.put(:flatzone_mock_mode, :error)
      assert {:error, :mock_error} = HttpMock.post_graphql("query Anything", %{})
    end

    test ":unauthorized mode returns :unauthorized" do
      Process.put(:flatzone_mock_mode, :unauthorized)
      assert {:error, :unauthorized} = HttpMock.post_graphql("query Anything", %{})
    end

    test ":graphql_errors mode returns errors[]" do
      Process.put(:flatzone_mock_mode, :graphql_errors)

      assert {:error, {:graphql_errors, [%{"message" => _}]}} =
               HttpMock.post_graphql("query Anything", %{})
    end

    test ":not_found mode makes ReportResults return nil" do
      Process.put(:flatzone_mock_mode, :not_found)

      assert {:ok, %{"report" => nil}} =
               HttpMock.post_graphql("query ReportResults { ... }", %{"id" => "x"})
    end
  end
end
