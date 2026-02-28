defmodule PrismaticWeb.PromptLibraryRunLiveTest do
  @moduledoc """
  Tests for PromptLibraryRunLive - interactive prompt execution.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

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

  describe "variable extraction" do
    test "extracts variables from content" do
      content = "Hello {{name}}, investigate {{target}} with {{scope}}"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["name", "target", "scope"]
    end

    test "handles content with no variables" do
      content = "No variables here at all"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == []
    end

    test "deduplicates repeated variables" do
      content = "{{name}} and {{name}} again {{target}} and {{target}}"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["name", "target"]
    end

    test "handles nested and adjacent variables" do
      content = "{{first}}{{second}} then {{third}}"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["first", "second", "third"]
    end
  end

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
end
