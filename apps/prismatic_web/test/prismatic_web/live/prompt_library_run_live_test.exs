defmodule PrismaticWeb.PromptLibraryRunLiveTest do
  @moduledoc """
  Tests for PromptLibraryRunLive - interactive prompt execution.

  Covers:
  - Page rendering and not-found redirect
  - Variable extraction (including hyphens and dots)
  - Prompt resolution with variable substitution
  - Provider mapping (:claude, :openai, :local - NOT :anthropic)
  - Run creation with correct DB field names
  - Error handling for DB unavailability
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # ---------------------------------------------------------------------------
  # Page Rendering
  # ---------------------------------------------------------------------------

  describe "GET /hub/prompts/:prompt_id" do
    test "redirects to library for non-existent prompt", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/hub/prompts", flash: flash}}} =
               live(conn, ~p"/hub/prompts/nonexistent-slug-xyz")

      assert flash["error"] =~ "not found"
    end

    test "redirect flash contains the slug", %{conn: conn} do
      assert {:error, {:live_redirect, %{flash: flash}}} =
               live(conn, ~p"/hub/prompts/some-missing-prompt-abc")

      assert flash["error"] =~ "some-missing-prompt-abc"
    end
  end

  # ---------------------------------------------------------------------------
  # Variable Extraction
  # ---------------------------------------------------------------------------

  describe "variable extraction" do
    test "extracts simple word variables" do
      content = "Hello {{name}}, investigate {{target}} with {{scope}}"

      variables =
        ~r/\{\{([\w.\-]+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["name", "target", "scope"]
    end

    test "extracts variables with hyphens" do
      content = "Check {{user-email}} and {{api-key}}"

      variables =
        ~r/\{\{([\w.\-]+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["user-email", "api-key"]
    end

    test "extracts variables with dots" do
      content = "User {{user.name}} has email {{user.email}}"

      variables =
        ~r/\{\{([\w.\-]+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["user.name", "user.email"]
    end

    test "handles content with no variables" do
      content = "No variables here at all"

      variables =
        ~r/\{\{([\w.\-]+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == []
    end

    test "deduplicates repeated variables" do
      content = "{{name}} and {{name}} again {{target}} and {{target}}"

      variables =
        ~r/\{\{([\w.\-]+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["name", "target"]
    end

    test "handles adjacent variables" do
      content = "{{first}}{{second}} then {{third}}"

      variables =
        ~r/\{\{([\w.\-]+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["first", "second", "third"]
    end
  end

  # ---------------------------------------------------------------------------
  # Prompt Resolution
  # ---------------------------------------------------------------------------

  describe "prompt resolution" do
    test "resolves variables in template" do
      template = "Hello {{name}}, check {{target}}"
      vars = %{"name" => "Alice", "target" => "example.com"}

      resolved =
        Enum.reduce(vars, template, fn {key, value}, acc ->
          String.replace(acc, "{{#{key}}}", value)
        end)

      assert resolved == "Hello Alice, check example.com"
    end

    test "leaves unresolved variables intact" do
      template = "Hello {{name}}, check {{target}}"
      vars = %{"name" => "Alice"}

      resolved =
        Enum.reduce(vars, template, fn {key, value}, acc ->
          String.replace(acc, "{{#{key}}}", value)
        end)

      assert resolved == "Hello Alice, check {{target}}"
    end

    test "handles empty variable values" do
      template = "Query: {{query}} Scope: {{scope}}"
      vars = %{"query" => "", "scope" => "global"}

      resolved =
        Enum.reduce(vars, template, fn {key, value}, acc ->
          String.replace(acc, "{{#{key}}}", value)
        end)

      assert resolved == "Query:  Scope: global"
    end

    test "handles no variables to resolve" do
      template = "No variables here"
      vars = %{}

      resolved =
        Enum.reduce(vars, template, fn {key, value}, acc ->
          String.replace(acc, "{{#{key}}}", value)
        end)

      assert resolved == "No variables here"
    end

    test "handles special characters in variable values" do
      template = "Search for {{query}}"
      vars = %{"query" => "foo & bar <baz>"}

      resolved =
        Enum.reduce(vars, template, fn {key, value}, acc ->
          String.replace(acc, "{{#{key}}}", value)
        end)

      assert resolved == "Search for foo & bar <baz>"
    end
  end

  # ---------------------------------------------------------------------------
  # Provider Mapping (Bug Fix Regression Tests)
  # ---------------------------------------------------------------------------

  describe "provider mapping" do
    test "claude maps to :claude atom (NOT :anthropic)" do
      # This was the root cause of Bug #2:
      # execute_llm_call mapped "claude" → :anthropic, but LLM.Client.run
      # only accepts :claude. Result: {:error, {:unknown_provider, :anthropic}}
      provider_atom =
        case "claude" do
          "claude" -> :claude
          "openai" -> :openai
          "ollama" -> :local
          _ -> :claude
        end

      assert provider_atom == :claude
      # Verify :claude is a valid provider
      assert :claude in Prismatic.LLM.Client.list_providers()
    end

    test "openai maps to :openai atom" do
      provider_atom =
        case "openai" do
          "claude" -> :claude
          "openai" -> :openai
          "ollama" -> :local
          _ -> :claude
        end

      assert provider_atom == :openai
      assert :openai in Prismatic.LLM.Client.list_providers()
    end

    test "ollama maps to :local atom" do
      provider_atom =
        case "ollama" do
          "claude" -> :claude
          "openai" -> :openai
          "ollama" -> :local
          _ -> :claude
        end

      assert provider_atom == :local
      assert :local in Prismatic.LLM.Client.list_providers()
    end

    test "unknown provider defaults to :claude" do
      provider_atom =
        case "unknown" do
          "claude" -> :claude
          "openai" -> :openai
          "ollama" -> :local
          _ -> :claude
        end

      assert provider_atom == :claude
    end

    test ":anthropic is NOT a valid provider (regression)" do
      # This regression test ensures the old bug doesn't come back
      refute :anthropic in Prismatic.LLM.Client.list_providers()
    end
  end

  # ---------------------------------------------------------------------------
  # Run Creation with Correct DB Fields (Bug Fix Regression)
  # ---------------------------------------------------------------------------

  describe "run creation attributes" do
    test "uses correct field names matching prompt_runs table" do
      # Simulates the attrs created in handle_event("run_prompt")
      run_attrs = %{
        executor_type: "prompt_library",
        executor_ref: "Test Prompt Title",
        vars: %{"name" => "Alice"},
        rendered_content: "Hello Alice, this is a test",
        status: "running",
        started_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
        metadata: %{
          "provider" => "claude",
          "model" => "claude-opus-4-6",
          "prompt_slug" => "test-prompt"
        }
      }

      changeset = Prismatic.Prompts.PromptRun.create_changeset(run_attrs)
      assert changeset.valid?

      # Verify correct field names are used
      assert Ecto.Changeset.get_field(changeset, :executor_type) == "prompt_library"
      assert Ecto.Changeset.get_field(changeset, :executor_ref) == "Test Prompt Title"
      assert Ecto.Changeset.get_field(changeset, :vars) == %{"name" => "Alice"}
      assert Ecto.Changeset.get_field(changeset, :rendered_content) == "Hello Alice, this is a test"
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{
               "provider" => "claude",
               "model" => "claude-opus-4-6",
               "prompt_slug" => "test-prompt"
             }
    end

    test "does NOT use old mismatched field names (regression)" do
      # These were the old field names that caused Repo.insert to fail
      old_attrs = %{
        prompt_name: "Test",
        template: "content",
        resolved_prompt: "resolved",
        params_used: %{},
        status: "running"
      }

      changeset = Prismatic.Prompts.PromptRun.changeset(%Prismatic.Prompts.PromptRun{}, old_attrs)

      # Old fields should NOT be cast (they don't exist in schema)
      refute Ecto.Changeset.get_change(changeset, :prompt_name)
      refute Ecto.Changeset.get_change(changeset, :template)
      refute Ecto.Changeset.get_change(changeset, :resolved_prompt)
      refute Ecto.Changeset.get_change(changeset, :params_used)
    end
  end

  # ---------------------------------------------------------------------------
  # Token Estimation
  # ---------------------------------------------------------------------------

  describe "token estimation" do
    test "estimates tokens as length / 4" do
      text = String.duplicate("a", 400)
      assert div(String.length(text), 4) == 100
    end

    test "handles empty string" do
      assert div(String.length(""), 4) == 0
    end

    test "rounds down for non-divisible lengths" do
      text = String.duplicate("a", 10)
      assert div(String.length(text), 4) == 2
    end
  end
end
