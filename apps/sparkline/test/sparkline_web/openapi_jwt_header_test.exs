defmodule SparklineWeb.OpenAPIJWTHeaderTest do
  @moduledoc """
  Tests that X-Workspace-ID is optional for JWT endpoints in OpenAPI spec.
  This enables smoother testing experience in Swagger UI.
  """

  use ExUnit.Case, async: true

  describe "JWT endpoints X-Workspace-ID optional" do
    test "POST /api/v1/analyze_jwt marks X-Workspace-ID as optional" do
      spec = SparklineWeb.ApiSpec.spec()

      # Find the analyze_jwt operation
      analyze_jwt_path = spec.paths["/api/v1/analyze_jwt"]
      assert analyze_jwt_path != nil, "analyze_jwt path should exist"

      post_op = analyze_jwt_path.post
      assert post_op != nil, "POST operation should exist"

      # Find X-Workspace-ID parameter
      workspace_param =
        Enum.find(post_op.parameters || [], fn param ->
          param.name == "X-Workspace-ID"
        end)

      assert workspace_param != nil, "X-Workspace-ID parameter should exist"

      assert workspace_param.required == false,
             "X-Workspace-ID should be optional (required: false)"

      assert workspace_param.description =~ "Optional", "Description should mention it's optional"
    end

    test "GET /api/v1/analyses/:id does not require X-Workspace-ID" do
      spec = SparklineWeb.ApiSpec.spec()

      # The OpenAPI spec will use {id} format for path parameter
      analyses_path = spec.paths["/api/v1/analyses/{id}"]
      assert analyses_path != nil, "analyses/{id} path should exist"

      # Get the GET operation
      get_op = Map.get(analyses_path, :get)
      assert get_op != nil, "GET operation should exist"

      # The API key endpoint (which is what shows in OpenAPI) doesn't have X-Workspace-ID at all
      # It derives workspace from the API key context
      workspace_param =
        Enum.find(get_op.parameters || [], fn param ->
          param.name == "X-Workspace-ID"
        end)

      # Should not have X-Workspace-ID parameter at all
      assert workspace_param == nil, "X-Workspace-ID should not be present in API key endpoint"
    end

    test "GET /api/v1/history does not require X-Workspace-ID header" do
      spec = SparklineWeb.ApiSpec.spec()

      # Find the history operation
      history_path = spec.paths["/api/v1/history"]
      assert history_path != nil, "history path should exist"

      get_op = history_path.get
      assert get_op != nil, "GET operation should exist"

      # Check that X-Workspace-ID is not in parameters
      workspace_param =
        Enum.find(get_op.parameters || [], fn param ->
          param.name == "X-Workspace-ID"
        end)

      # History endpoint should not have X-Workspace-ID at all
      assert workspace_param == nil,
             "X-Workspace-ID parameter should not exist for history endpoint"
    end
  end
end
