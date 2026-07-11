defmodule Prismatic.PromptLibrary.RendererTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Renderer
  alias Prismatic.PromptLibrary.Version

  defp version(fields) do
    struct(
      Version,
      Map.merge(%{variable_schema: %{"name" => %{"type" => "string"}}}, Map.new(fields))
    )
  end

  describe "resource limits" do
    test "rejects a rendered prompt whose total size exceeds the max rendered bytes" do
      v =
        version(%{
          variable_schema: %{"big" => %{"type" => "text"}},
          system_template: "{{big}}",
          developer_template: "{{big}}",
          user_template: "{{big}}",
          assistant_prefill_template: "{{big}}"
        })

      # Each role renders ~150_000 bytes; four roles sum past the 500_000 cap,
      # while each individual template stays under the per-template cap.
      big = String.duplicate("a", 150_000)

      assert {:error, %Error{code: :template_parse_error}} = Renderer.render(v, %{"big" => big})
    end
  end

  describe "role ordering and presence" do
    test "renders all four roles in fixed order when all templates are present" do
      v =
        version(%{
          system_template: "sys {{name}}",
          developer_template: "dev {{name}}",
          user_template: "user {{name}}",
          assistant_prefill_template: "assistant {{name}}"
        })

      assert {:ok, messages} = Renderer.render(v, %{"name" => "Ada"})

      assert messages == [
               %{role: :system, content: "sys Ada"},
               %{role: :developer, content: "dev Ada"},
               %{role: :user, content: "user Ada"},
               %{role: :assistant, content: "assistant Ada"}
             ]
    end

    test "omits roles whose template field is nil, preserving order" do
      v = version(%{system_template: "sys {{name}}", user_template: "user {{name}}"})

      assert {:ok, [%{role: :system}, %{role: :user}]} = Renderer.render(v, %{"name" => "Ada"})
    end

    test "user-only renders just the user role" do
      v = version(%{user_template: "hello {{name}}"})

      assert {:ok, [%{role: :user, content: "hello Ada"}]} =
               Renderer.render(v, %{"name" => "Ada"})
    end

    test "never silently drops present system/developer content" do
      v =
        version(%{
          system_template: "S",
          developer_template: "D",
          user_template: "U"
        })

      assert {:ok, messages} = Renderer.render(v, %{"name" => "x"})
      roles = Enum.map(messages, & &1.role)
      assert :system in roles
      assert :developer in roles
    end
  end

  describe "substitution" do
    test "substitutes a plain identifier" do
      v = version(%{user_template: "Hi {{name}}!"})
      assert {:ok, [%{content: "Hi Ada!"}]} = Renderer.render(v, %{"name" => "Ada"})
    end

    test "allows surrounding whitespace inside braces" do
      v = version(%{user_template: "Hi {{  name  }}!"})
      assert {:ok, [%{content: "Hi Ada!"}]} = Renderer.render(v, %{"name" => "Ada"})
    end

    test "renders a map-typed variable as JSON" do
      v =
        struct(Version, %{
          variable_schema: %{"payload" => %{"type" => "map"}},
          user_template: "data={{payload}}"
        })

      assert {:ok, [%{content: content}]} = Renderer.render(v, %{"payload" => %{"k" => 1}})
      assert content == ~s(data={"k":1})
    end

    test "renders a list-typed variable as JSON" do
      v =
        struct(Version, %{
          variable_schema: %{"items" => %{"type" => "list"}},
          user_template: "items={{items}}"
        })

      assert {:ok, [%{content: ~s(items=[1,2,3])}]} = Renderer.render(v, %{"items" => [1, 2, 3]})
    end
  end

  describe "parse errors" do
    test "rejects a template referencing an undefined variable" do
      v = version(%{user_template: "Hi {{ghost}}"})

      assert {:error, %Error{code: :template_parse_error, path: [:user_template]}} =
               Renderer.render(v, %{"name" => "Ada"})
    end

    test "rejects unbalanced braces" do
      v = version(%{user_template: "Hi {{name"})

      assert {:error, %Error{code: :template_parse_error, path: [:user_template]}} =
               Renderer.render(v, %{"name" => "Ada"})
    end

    test "rejects non-identifier / code-looking expressions" do
      for bad <- ["{{ System.halt() }}", "{{a.b}}", "{{ <%= 1 %> }}", "{{a|b}}"] do
        v = version(%{user_template: bad})

        assert {:error, %Error{code: :template_parse_error}} =
                 Renderer.render(v, %{"name" => "Ada"})
      end
    end

    test "path identifies the failing field (system_template)" do
      v = version(%{system_template: "{{ghost}}", user_template: "ok"})

      assert {:error, %Error{path: [:system_template]}} = Renderer.render(v, %{"name" => "x"})
    end

    test "rejects an oversized template" do
      big = String.duplicate("a", 100_001)
      v = version(%{user_template: big})

      assert {:error, %Error{code: :template_parse_error}} = Renderer.render(v, %{"name" => "x"})
    end
  end

  describe "variable validation bubbling" do
    test "bubbles a VariableValidator error straight through" do
      v = version(%{user_template: "Hi {{name}}"})
      assert {:error, %Error{code: :missing_variable}} = Renderer.render(v, %{})
    end
  end

  describe "determinism" do
    test "same version + variables produce byte-identical output across calls" do
      v =
        version(%{
          system_template: "s {{name}}",
          user_template: "u {{name}}"
        })

      r1 = Renderer.render(v, %{"name" => "Ada"})
      r2 = Renderer.render(v, %{"name" => "Ada"})

      assert r1 == r2
    end
  end
end
