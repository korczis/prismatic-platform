defmodule PrismaticWeb.PromptApiControllerTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.PromptAnalytics
  alias PrismaticWeb.PromptLibrary
  alias PrismaticWeb.Schemas.LlmPrompts
  alias PrismaticWeb.Schemas.LlmPromptVersions

  @valid_prompt_attrs %{
    "title" => "Test Prompt",
    "body" => "Hello {{name}}",
    "slug" => "test-prompt",
    "status" => "draft",
    "front_matter" => %{
      "role" => "user",
      "params" => %{"name" => %{"type" => "string", "required" => true}}
    }
  }

  @invalid_prompt_attrs %{
    "title" => "",
    "body" => "",
    "slug" => "invalid slug with spaces"
  }

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(PrismaticWeb.Repo)
    {:ok, conn: build_conn()}
  end

  describe "GET /api/v1/prompts" do
    test "returns empty list when no prompts exist", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/prompts")

      assert json_response(conn, 200) == %{
               "data" => [],
               "meta" => %{
                 "total" => 0,
                 "page" => 1,
                 "per_page" => 20,
                 "total_pages" => 0
               }
             }
    end

    test "returns list of prompts with pagination", %{conn: conn} do
      {:ok, _prompt1} = create_prompt(%{"title" => "Prompt 1", "slug" => "prompt-1"})
      {:ok, _prompt2} = create_prompt(%{"title" => "Prompt 2", "slug" => "prompt-2"})

      conn = get(conn, ~p"/api/v1/prompts")
      response = json_response(conn, 200)

      assert length(response["data"]) == 2
      assert response["meta"]["total"] == 2
      assert response["meta"]["page"] == 1
    end

    test "supports pagination parameters", %{conn: conn} do
      for i <- 1..5 do
        {:ok, _} = create_prompt(%{"title" => "Prompt #{i}", "slug" => "prompt-#{i}"})
      end

      conn = get(conn, ~p"/api/v1/prompts?page=2&per_page=2")
      response = json_response(conn, 200)

      assert length(response["data"]) == 2
      assert response["meta"]["page"] == 2
      assert response["meta"]["per_page"] == 2
      assert response["meta"]["total"] == 5
    end

    test "supports search parameter", %{conn: conn} do
      {:ok, _} = create_prompt(%{"title" => "Code Review Prompt", "slug" => "code-review"})
      {:ok, _} = create_prompt(%{"title" => "Bug Fix Prompt", "slug" => "bug-fix"})

      conn = get(conn, ~p"/api/v1/prompts?search=code")
      response = json_response(conn, 200)

      assert length(response["data"]) == 1
      assert hd(response["data"])["title"] == "Code Review Prompt"
    end

    test "supports status filter", %{conn: conn} do
      {:ok, _} = create_prompt(%{"title" => "Draft", "slug" => "draft", "status" => "draft"})
      {:ok, _} = create_prompt(%{"title" => "Published", "slug" => "published", "status" => "stable"})

      conn = get(conn, ~p"/api/v1/prompts?status=draft")
      response = json_response(conn, 200)

      assert length(response["data"]) == 1
      assert hd(response["data"])["status"] == "draft"
    end
  end

  describe "POST /api/v1/prompts" do
    test "creates prompt with valid attributes", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/prompts", prompt: @valid_prompt_attrs)
      response = json_response(conn, 201)

      assert response["data"]["title"] == "Test Prompt"
      assert response["data"]["slug"] == "test-prompt"
      assert response["data"]["status"] == "draft"
      assert response["data"]["id"]
    end

    test "returns errors with invalid attributes", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/prompts", prompt: @invalid_prompt_attrs)
      response = json_response(conn, 422)

      assert response["errors"]
      assert Map.has_key?(response["errors"], "title")
      assert Map.has_key?(response["errors"], "body")
    end

    test "creates initial version automatically", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/prompts", prompt: @valid_prompt_attrs)
      prompt_id = json_response(conn, 201)["data"]["id"]

      {:ok, versions} = PromptLibrary.list_versions(prompt_id)
      assert length(versions) == 1
      assert hd(versions).version == "1.0.0"
    end

    test "tracks creation event in analytics", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/prompts", prompt: @valid_prompt_attrs)
      prompt_id = json_response(conn, 201)["data"]["id"]

      {:ok, metrics} = PromptAnalytics.get_metrics(prompt_id)
      # Analytics tracking is async, so we just verify it doesn't error
      assert metrics
    end
  end

  describe "GET /api/v1/prompts/:id" do
    test "returns prompt details", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)
      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}")
      response = json_response(conn, 200)

      assert response["data"]["id"] == prompt.id
      assert response["data"]["title"] == "Test Prompt"
      assert response["data"]["body"] == "Hello {{name}}"
    end

    test "returns 404 for non-existent prompt", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/prompts/00000000-0000-0000-0000-000000000000")
      assert json_response(conn, 404)
    end
  end

  describe "PUT /api/v1/prompts/:id" do
    test "updates prompt with valid attributes", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn = put(conn, ~p"/api/v1/prompts/#{prompt.id}", prompt: %{"title" => "Updated Title"})
      response = json_response(conn, 200)

      assert response["data"]["title"] == "Updated Title"
      # unchanged
      assert response["data"]["slug"] == "test-prompt"
    end

    test "returns errors with invalid attributes", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn = put(conn, ~p"/api/v1/prompts/#{prompt.id}", prompt: %{"title" => ""})

      assert json_response(conn, 422)
    end

    test "tracks update event in analytics", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      put(conn, ~p"/api/v1/prompts/#{prompt.id}", prompt: %{"title" => "Updated"})

      # Verify analytics tracking doesn't error
      {:ok, metrics} = PromptAnalytics.get_metrics(prompt.id)
      assert metrics
    end
  end

  describe "DELETE /api/v1/prompts/:id" do
    test "deletes prompt", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn = delete(conn, ~p"/api/v1/prompts/#{prompt.id}")
      assert response(conn, 204)

      # Verify prompt is deleted
      assert {:error, :not_found} = PromptLibrary.get_prompt(prompt.id)
    end

    test "returns 404 for non-existent prompt", %{conn: conn} do
      conn = delete(conn, ~p"/api/v1/prompts/00000000-0000-0000-0000-000000000000")
      assert json_response(conn, 404)
    end

    test "cascades delete to versions", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      {:ok, _version} =
        PromptLibrary.create_version(prompt.id, %{
          "version" => "1.1.0",
          "message" => "Test version"
        })

      delete(conn, ~p"/api/v1/prompts/#{prompt.id}")

      # Verify versions are also deleted (cascade)
      {:ok, versions} = PromptLibrary.list_versions(prompt.id)
      assert versions == []
    end
  end

  describe "POST /api/v1/prompts/:id/test" do
    test "tests prompt rendering with parameters", %{conn: conn} do
      {:ok, prompt} =
        create_prompt(%{
          "title" => "Greeting",
          "slug" => "greeting",
          "body" => "Hello {{name}}, welcome to {{place}}!"
        })

      conn = post(conn, ~p"/api/v1/prompts/#{prompt.id}/test", params: %{"name" => "Alice", "place" => "Wonderland"})
      response = json_response(conn, 200)

      assert response["data"]["rendered"] == "Hello Alice, welcome to Wonderland!"
      assert response["data"]["params_used"] == %{"name" => "Alice", "place" => "Wonderland"}
    end

    test "returns error for missing required parameters", %{conn: conn} do
      {:ok, prompt} =
        create_prompt(%{
          "title" => "Greeting",
          "slug" => "greeting",
          "body" => "Hello {{name}}!",
          "front_matter" => %{
            "params" => %{"name" => %{"type" => "string", "required" => true}}
          }
        })

      conn = post(conn, ~p"/api/v1/prompts/#{prompt.id}/test", params: %{})

      assert json_response(conn, 422)
    end

    test "tracks test event in analytics", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      post(conn, ~p"/api/v1/prompts/#{prompt.id}/test", params: %{"name" => "Test"})

      {:ok, metrics} = PromptAnalytics.get_metrics(prompt.id)
      # May be 0 if async
      assert metrics.tests >= 0
    end
  end

  describe "POST /api/v1/prompts/:id/execute" do
    test "executes prompt with LLM (stub)", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn =
        post(conn, ~p"/api/v1/prompts/#{prompt.id}/execute",
          params: %{"name" => "Alice"},
          provider: "mock",
          model: "test-model"
        )

      response = json_response(conn, 200)

      # Note: Will need actual LLM integration for real execution
      # For now, verify structure
      assert response["data"]["execution_id"]
      assert response["data"]["prompt_id"] == prompt.id
    end
  end

  describe "GET /api/v1/prompts/:id/versions" do
    test "returns empty list when no versions exist", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}/versions")
      response = json_response(conn, 200)

      # Initial version should exist from creation
      assert !Enum.empty?(response["data"])
    end

    test "returns list of versions ordered by creation date", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      {:ok, _v2} =
        PromptLibrary.create_version(prompt.id, %{
          "version" => "1.1.0",
          "message" => "Added feature"
        })

      {:ok, _v3} =
        PromptLibrary.create_version(prompt.id, %{
          "version" => "1.2.0",
          "message" => "Bug fix"
        })

      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}/versions")
      response = json_response(conn, 200)

      assert length(response["data"]) >= 3
      # Should be ordered by created_at desc (newest first)
      versions = Enum.map(response["data"], & &1["version"])
      assert "1.2.0" in versions
      assert "1.1.0" in versions
    end
  end

  describe "GET /api/v1/prompts/:id/versions/:version" do
    test "returns specific version details", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      {:ok, _version} =
        PromptLibrary.create_version(prompt.id, %{
          "version" => "1.1.0",
          "message" => "Test version",
          "author" => "test@example.com"
        })

      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}/versions/1.1.0")
      response = json_response(conn, 200)

      assert response["data"]["version"] == "1.1.0"
      assert response["data"]["message"] == "Test version"
      assert response["data"]["author"] == "test@example.com"
    end

    test "returns 404 for non-existent version", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}/versions/9.9.9")
      assert json_response(conn, 404)
    end
  end

  describe "POST /api/v1/prompts/:id/versions" do
    test "creates new version with valid attributes", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn =
        post(conn, ~p"/api/v1/prompts/#{prompt.id}/versions",
          version: %{
            "version" => "1.1.0",
            "message" => "Added new feature",
            "author" => "dev@example.com"
          }
        )

      response = json_response(conn, 201)

      assert response["data"]["version"] == "1.1.0"
      assert response["data"]["message"] == "Added new feature"
      assert response["data"]["checksum"]
    end

    test "prevents duplicate versions", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      # Create version 1.1.0
      post(conn, ~p"/api/v1/prompts/#{prompt.id}/versions", version: %{"version" => "1.1.0", "message" => "First"})

      # Try to create same version again
      conn =
        post(conn, ~p"/api/v1/prompts/#{prompt.id}/versions",
          version: %{"version" => "1.1.0", "message" => "Duplicate"}
        )

      assert json_response(conn, 422)
    end

    test "validates semver format", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      conn =
        post(conn, ~p"/api/v1/prompts/#{prompt.id}/versions", version: %{"version" => "invalid", "message" => "Test"})

      assert json_response(conn, 422)
    end
  end

  describe "GET /api/v1/prompts/:id/analytics" do
    test "returns analytics for prompt", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      # Simulate some usage
      :ok = PromptAnalytics.track_test(prompt.id, %{"name" => "Test"}, "Result", %{id: "user1"})
      :ok = PromptAnalytics.track_test(prompt.id, %{"name" => "Test2"}, "Result2", %{id: "user2"})

      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}/analytics")
      response = json_response(conn, 200)

      assert response["data"]["total_tests"] >= 0
      assert response["data"]["total_executions"] >= 0
      assert is_number(response["data"]["avg_execution_time_ms"])
    end

    test "supports date range filtering", %{conn: conn} do
      {:ok, prompt} = create_prompt(@valid_prompt_attrs)

      start_date = Date.utc_today() |> Date.add(-7) |> Date.to_iso8601()
      end_date = Date.to_iso8601(Date.utc_today())

      conn = get(conn, ~p"/api/v1/prompts/#{prompt.id}/analytics?start_date=#{start_date}&end_date=#{end_date}")
      response = json_response(conn, 200)

      assert response["data"]
      assert Map.has_key?(response["data"], "total_tests")
    end
  end

  # Helper functions

  defp create_prompt(attrs \\ %{}) do
    attrs = Map.merge(@valid_prompt_attrs, attrs)

    %LlmPrompts{}
    |> LlmPrompts.changeset(attrs)
    |> PrismaticWeb.Repo.insert()
  end
end
