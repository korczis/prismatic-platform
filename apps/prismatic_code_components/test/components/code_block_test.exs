defmodule PrismaticCodeComponents.CodeBlockTest do
  use ExUnit.Case

  import Phoenix.Component
  import Phoenix.LiveViewTest

  alias PrismaticCodeComponents.CodeBlock

  describe "prismatic_code_block/1" do
    test "renders basic code block" do
      assigns = %{
        language: "elixir",
        code: "def hello, do: :world"
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} />
      """)

      assert html =~ "prismatic-code-block"
      assert html =~ ~s(data-language="elixir")
      assert html =~ "def hello, do: :world"
      assert html =~ "language-elixir"
    end

    test "renders with custom theme" do
      assigns = %{
        language: "python",
        code: "print('hello')",
        theme: "prismatic-purple"
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} theme={@theme} />
      """)

      assert html =~ ~s(data-theme="prismatic-purple")
      assert html =~ "prismatic-code-block"
    end

    test "renders with features" do
      assigns = %{
        language: "javascript",
        code: "console.log('test')",
        features: [:copy, :line_numbers, :badge]
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} features={@features} />
      """)

      assert html =~ "prismatic-copy-button"
      assert html =~ "prismatic-line-numbers"
      assert html =~ "JavaScript"  # language badge
    end

    test "renders with title and filename" do
      assigns = %{
        language: "typescript",
        code: "const x: number = 42;",
        title: "Example Code",
        filename: "example.ts"
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block
        language={@language}
        code={@code}
        title={@title}
        filename={@filename}
      />
      """)

      assert html =~ "Example Code"
      assert html =~ "example.ts"
    end

    test "renders with highlight lines" do
      assigns = %{
        language: "python",
        code: "line1\nline2\nline3",
        highlight_lines: [2]
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block
        language={@language}
        code={@code}
        highlight_lines={@highlight_lines}
      />
      """)

      assert html =~ ~s(data-highlight-lines="[2]")
    end

    test "validates and normalizes language" do
      assigns = %{
        language: "INVALID_LANG",
        code: "some code"
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} />
      """)

      # Should fallback to plaintext for invalid language
      assert html =~ ~s(data-language="plaintext")
      assert html =~ "language-plaintext"
    end

    test "validates and normalizes theme" do
      assigns = %{
        language: "elixir",
        code: "def test, do: :ok",
        theme: "invalid-theme"
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} theme={@theme} />
      """)

      # Should fallback to github-dark for invalid theme
      assert html =~ ~s(data-theme="github-dark")
    end

    test "generates unique ID when not provided" do
      assigns = %{
        language: "elixir",
        code: "def test, do: :ok"
      }

      html1 = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} />
      """)

      html2 = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} />
      """)

      # Extract IDs from both renders
      [id1] = Regex.run(~r/id="(prismatic-code-\d+)"/, html1, capture: :all_but_first)
      [id2] = Regex.run(~r/id="(prismatic-code-\d+)"/, html2, capture: :all_but_first)

      assert id1 != id2
      assert String.starts_with?(id1, "prismatic-code-")
      assert String.starts_with?(id2, "prismatic-code-")
    end

    test "uses provided ID" do
      assigns = %{
        language: "elixir",
        code: "def test, do: :ok",
        id: "my-custom-id"
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} id={@id} />
      """)

      assert html =~ ~s(id="my-custom-id")
    end

    test "handles empty code gracefully" do
      assigns = %{
        language: "elixir",
        code: ""
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block language={@language} code={@code} />
      """)

      assert html =~ "prismatic-code-block"
      assert html =~ ~s(data-language="elixir")
    end

    test "sanitizes highlight_lines input" do
      assigns = %{
        language: "python",
        code: "line1\nline2\nline3",
        highlight_lines: [1, "invalid", 2, -1, 2, 3.5]  # Mixed valid/invalid input
      }

      html = rendered_to_string(~H"""
      <CodeBlock.prismatic_code_block
        language={@language}
        code={@code}
        highlight_lines={@highlight_lines}
      />
      """)

      # Should filter to valid integers, dedupe, and sort
      assert html =~ ~s(data-highlight-lines="[1,2]")
    end
  end
end