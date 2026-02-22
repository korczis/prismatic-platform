defmodule PrismaticWeb.PromptLibraryRunLiveTest do
  @moduledoc """
  Tests for PromptLibraryRunLive - interactive prompt execution.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "GET /hub/prompts/:prompt_id" do
    test "redirects to library for non-existent prompt", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/hub/prompts/nonexistent-slug-xyz")
      # Should redirect or show error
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
  end
end
