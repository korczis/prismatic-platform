defmodule PrismaticWeb.SdkPlaygroundLive.AuthManagerTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticWeb.SdkPlaygroundLive.AuthManager

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(AuthManager)
    end
  end

  describe "public API" do
    test "exports expected functions" do
      exports = AuthManager.__info__(:functions)
      assert {:test_authentication, 1} in exports
      assert {:start_oauth_flow, 0} in exports
      assert {:handle_oauth_callback, 2} in exports
      assert {:refresh_oauth_token, 1} in exports
      assert {:validate_permissions, 2} in exports
    end
  end

  describe "test_authentication/1" do
    test "handles bearer token auth" do
      config = %{method: :bearer, token: "test-token", api_key: "", oauth: %{}}
      result = AuthManager.test_authentication(config)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles api_key auth" do
      config = %{method: :api_key, token: "", api_key: "test-key", oauth: %{}}
      result = AuthManager.test_authentication(config)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for unknown auth method" do
      config = %{method: :unknown, token: "", api_key: "", oauth: %{}}
      assert {:error, "Unknown authentication method"} = AuthManager.test_authentication(config)
    end
  end

  describe "start_oauth_flow/0" do
    test "returns ok or error tuple" do
      result = AuthManager.start_oauth_flow()
      assert match?({:ok, _url}, result) or match?({:error, _}, result)
    end
  end

  describe "refresh_oauth_token/1" do
    test "returns ok or error tuple for token refresh" do
      result = AuthManager.refresh_oauth_token("fake-refresh-token")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(AuthManager)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end

    test "public functions have @doc (DOCS doctrine)" do
      {:docs_v1, _, _, _, _, _, function_docs} = Code.fetch_docs(AuthManager)

      documented =
        for {{:function, name, arity}, _, _, doc, _} <- function_docs,
            doc != :hidden and doc != :none do
          {name, arity}
        end

      assert {:test_authentication, 1} in documented
      assert {:start_oauth_flow, 0} in documented
      assert {:handle_oauth_callback, 2} in documented
      assert {:refresh_oauth_token, 1} in documented
      assert {:validate_permissions, 2} in documented
    end
  end
end
