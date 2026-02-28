defmodule SparklineWeb.Schemas.AuthApiTest do
  use ExUnit.Case, async: true

  alias SparklineWeb.Schemas.AuthApi

  describe "schema definitions" do
    test "all request schemas are valid" do
      # Test that all request schemas compile and have required fields
      assert %{title: "RegisterRequest"} = AuthApi.RegisterRequest.schema()
      assert %{title: "LoginRequest"} = AuthApi.LoginRequest.schema()
      assert %{title: "RefreshRequest"} = AuthApi.RefreshRequest.schema()
      assert %{title: "ForgotPasswordRequest"} = AuthApi.ForgotPasswordRequest.schema()
      assert %{title: "ResetPasswordRequest"} = AuthApi.ResetPasswordRequest.schema()
    end

    test "all response schemas are valid" do
      # Test that all response schemas compile and have required fields
      assert %{title: "RegisterResponse"} = AuthApi.RegisterResponse.schema()
      assert %{title: "LoginResponse"} = AuthApi.LoginResponse.schema()
      assert %{title: "RefreshResponse"} = AuthApi.RefreshResponse.schema()
      assert %{title: "LogoutResponse"} = AuthApi.LogoutResponse.schema()
      assert %{title: "UserResponse"} = AuthApi.UserResponse.schema()
      assert %{title: "MessageResponse"} = AuthApi.MessageResponse.schema()
    end

    test "all component schemas are valid" do
      # Test that all component schemas compile
      assert %{title: "UserData"} = AuthApi.UserData.schema()
      assert %{title: "UserDataDetailed"} = AuthApi.UserDataDetailed.schema()
      assert %{title: "WorkspaceData"} = AuthApi.WorkspaceData.schema()
      assert %{title: "WorkspaceWithRole"} = AuthApi.WorkspaceWithRole.schema()
      assert %{title: "TokenData"} = AuthApi.TokenData.schema()
      assert %{title: "AuthErrorResponse"} = AuthApi.ErrorResponse.schema()
      assert %{title: "AccountLockedResponse"} = AuthApi.AccountLockedResponse.schema()
    end

    test "RegisterRequest has correct required fields" do
      schema = AuthApi.RegisterRequest.schema()
      assert [:user] = schema.required
      assert %{email: _, password: _} = schema.properties.user.properties
    end

    test "LoginRequest has correct required fields" do
      schema = AuthApi.LoginRequest.schema()
      assert [:email, :password] = schema.required
      assert %{email: _, password: _} = schema.properties
    end

    test "RefreshRequest has correct required fields" do
      schema = AuthApi.RefreshRequest.schema()
      assert [:refresh_token] = schema.required
      assert %{refresh_token: _} = schema.properties
    end

    test "RegisterResponse has nested structure" do
      schema = AuthApi.RegisterResponse.schema()
      assert [:data] = schema.required
      data_props = schema.properties.data.properties

      # Check that user, workspace, and tokens are present
      assert Map.has_key?(data_props, :user)
      assert Map.has_key?(data_props, :workspace)
      assert Map.has_key?(data_props, :tokens)
    end

    test "UserData has correct fields" do
      schema = AuthApi.UserData.schema()
      assert [:id, :email, :created_at] = schema.required
      assert %{id: _, email: _, confirmed_at: _, created_at: _} = schema.properties
    end

    test "TokenData has correct fields" do
      schema = AuthApi.TokenData.schema()
      assert [:access_token, :refresh_token, :token_type, :expires_in] = schema.required
      props = schema.properties
      assert Map.has_key?(props, :access_token)
      assert Map.has_key?(props, :refresh_token)
      assert Map.has_key?(props, :token_type)
      assert Map.has_key?(props, :expires_in)
    end

    test "ErrorResponse has correct error structure" do
      schema = AuthApi.ErrorResponse.schema()
      assert [:error] = schema.required
      error_props = schema.properties.error.properties
      assert Map.has_key?(error_props, :code)
      assert Map.has_key?(error_props, :message)
      assert Map.has_key?(error_props, :details)
      assert Map.has_key?(error_props, :field_errors)
    end
  end

  describe "schema examples" do
    test "all schemas have examples" do
      # Test that schemas include examples for documentation
      assert AuthApi.RegisterRequest.schema().example
      assert AuthApi.LoginRequest.schema().example
      assert AuthApi.RefreshRequest.schema().example
      assert AuthApi.RegisterResponse.schema().example
      assert AuthApi.LoginResponse.schema().example
      assert AuthApi.RefreshResponse.schema().example
      assert AuthApi.LogoutResponse.schema().example
      assert AuthApi.UserResponse.schema().example
      assert AuthApi.ErrorResponse.schema().example
      assert AuthApi.AccountLockedResponse.schema().example
    end
  end

  describe "validation constraints" do
    test "password fields have minLength constraint" do
      register_schema = AuthApi.RegisterRequest.schema()
      assert register_schema.properties.user.properties.password.minLength == 8

      reset_schema = AuthApi.ResetPasswordRequest.schema()
      assert reset_schema.properties.password.minLength == 8
    end

    test "email fields have format constraint" do
      register_schema = AuthApi.RegisterRequest.schema()
      assert register_schema.properties.user.properties.email.format == :email

      login_schema = AuthApi.LoginRequest.schema()
      assert login_schema.properties.email.format == :email
    end

    test "error codes have enum constraint" do
      error_schema = AuthApi.ErrorResponse.schema()
      error_codes = error_schema.properties.error.properties.code.enum
      assert "invalid_credentials" in error_codes
      assert "unauthorized" in error_codes
      assert "validation_error" in error_codes
    end

    test "subscription plans have enum constraint" do
      workspace_schema = AuthApi.WorkspaceData.schema()
      plans = workspace_schema.properties.subscription_plan.enum
      assert "free" in plans
      assert "pro" in plans
      assert "team" in plans
      assert "enterprise" in plans
    end

    test "workspace roles have enum constraint" do
      workspace_role_schema = AuthApi.WorkspaceWithRole.schema()
      roles = workspace_role_schema.properties.role.enum
      assert "owner" in roles
      assert "admin" in roles
      assert "member" in roles
      assert "viewer" in roles
    end
  end
end
