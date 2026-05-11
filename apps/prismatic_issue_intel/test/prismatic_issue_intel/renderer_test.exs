defmodule PrismaticIssueIntel.RendererTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Renderer

  describe "Renderer behaviour" do
    test "Default renderer implements the behaviour" do
      Code.ensure_loaded!(Renderer.Default)
      assert function_exported?(Renderer.Default, :to_markdown, 2)
    end

    test "dispatches via configured renderer to produce markdown" do
      issue = %Issue{
        title: "renderer dispatch",
        severity: :p2,
        issue_type: :bug,
        description: %{summary: "test"}
      }

      markdown = Renderer.Default.to_markdown(issue, [])
      assert is_binary(markdown)
      assert markdown =~ "renderer dispatch"
    end
  end
end
