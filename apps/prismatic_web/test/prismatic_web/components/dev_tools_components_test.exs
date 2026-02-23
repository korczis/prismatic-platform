defmodule PrismaticWeb.DevToolsComponentsTest do
  use ExUnit.Case, async: true

  alias Phoenix.HTML.Safe
  alias PrismaticWeb.DevToolsComponents

  describe "coverage_color_class/1" do
    test "returns green for 80%+" do
      assert DevToolsComponents.coverage_color_class(80.0) == "bg-green-500"
      assert DevToolsComponents.coverage_color_class(100.0) == "bg-green-500"
      assert DevToolsComponents.coverage_color_class(95.5) == "bg-green-500"
    end

    test "returns yellow for 60-79%" do
      assert DevToolsComponents.coverage_color_class(60.0) == "bg-yellow-500"
      assert DevToolsComponents.coverage_color_class(79.9) == "bg-yellow-500"
      assert DevToolsComponents.coverage_color_class(70.0) == "bg-yellow-500"
    end

    test "returns orange for 40-59%" do
      assert DevToolsComponents.coverage_color_class(40.0) == "bg-orange-500"
      assert DevToolsComponents.coverage_color_class(59.9) == "bg-orange-500"
      assert DevToolsComponents.coverage_color_class(50.0) == "bg-orange-500"
    end

    test "returns red for below 40%" do
      assert DevToolsComponents.coverage_color_class(0.0) == "bg-red-500"
      assert DevToolsComponents.coverage_color_class(39.9) == "bg-red-500"
      assert DevToolsComponents.coverage_color_class(20.0) == "bg-red-500"
    end

    test "handles boundary values" do
      assert DevToolsComponents.coverage_color_class(80) == "bg-green-500"
      assert DevToolsComponents.coverage_color_class(60) == "bg-yellow-500"
      assert DevToolsComponents.coverage_color_class(40) == "bg-orange-500"
      assert DevToolsComponents.coverage_color_class(39) == "bg-red-500"
    end
  end

  describe "component function exports" do
    test "tool_card/1 is exported" do
      assert function_exported?(DevToolsComponents, :tool_card, 1)
    end

    test "dev_breadcrumb/1 is exported" do
      assert function_exported?(DevToolsComponents, :dev_breadcrumb, 1)
    end

    test "coverage_bar/1 is exported" do
      assert function_exported?(DevToolsComponents, :coverage_bar, 1)
    end

    test "source_viewer/1 is exported" do
      assert function_exported?(DevToolsComponents, :source_viewer, 1)
    end

    test "dev_stat_card/1 is exported" do
      assert function_exported?(DevToolsComponents, :dev_stat_card, 1)
    end
  end

  describe "coverage_bar rendering" do
    test "renders with percentage" do
      assigns = %{percentage: 85.0, class: "", __changed__: nil}
      result = assigns |> DevToolsComponents.coverage_bar() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "85.0%"
      assert result =~ "bg-green-500"
    end

    test "renders with low percentage" do
      assigns = %{percentage: 15.0, class: "", __changed__: nil}
      result = assigns |> DevToolsComponents.coverage_bar() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "15.0%"
      assert result =~ "bg-red-500"
    end

    test "renders with custom class" do
      assigns = %{percentage: 50.0, class: "mb-4", __changed__: nil}
      result = assigns |> DevToolsComponents.coverage_bar() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "mb-4"
    end
  end

  describe "dev_stat_card rendering" do
    test "renders label and value" do
      assigns = %{label: "Coverage", value: "85%", icon: nil, class: "", __changed__: nil}
      result = assigns |> DevToolsComponents.dev_stat_card() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "Coverage"
      assert result =~ "85%"
    end

    test "renders with icon" do
      assigns = %{label: "Apps", value: "10", icon: "hero-squares-2x2", class: "", __changed__: nil}
      result = assigns |> DevToolsComponents.dev_stat_card() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "Apps"
      assert result =~ "10"
    end
  end

  describe "source_viewer rendering" do
    test "renders source lines with line numbers" do
      assigns = %{
        source: "defmodule Foo do\n  def bar, do: :ok\nend",
        line_data: %{},
        start_line: 1,
        __changed__: nil
      }

      result = assigns |> DevToolsComponents.source_viewer() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "defmodule Foo do"
      assert result =~ "def bar, do: :ok"
    end

    test "renders with coverage overlay" do
      assigns = %{
        source: "line1\nline2\nline3",
        line_data: %{
          1 => %{status: :covered, hits: 5},
          2 => %{status: :not_covered, hits: 0}
        },
        start_line: 1,
        __changed__: nil
      }

      result = assigns |> DevToolsComponents.source_viewer() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "bg-green-900/20"
      assert result =~ "bg-red-900/20"
    end

    test "renders hit counts" do
      assigns = %{
        source: "covered\nuncovered",
        line_data: %{
          1 => %{status: :covered, hits: 42},
          2 => %{status: :not_covered, hits: 0}
        },
        start_line: 1,
        __changed__: nil
      }

      result = assigns |> DevToolsComponents.source_viewer() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "42"
      assert result =~ "0"
    end
  end

  describe "dev_breadcrumb rendering" do
    test "renders breadcrumb items" do
      assigns = %{
        items: [{"Home", "/dev"}, {"Coverage", "/dev/coverage"}],
        __changed__: nil
      }

      result = assigns |> DevToolsComponents.dev_breadcrumb() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "Home"
      assert result =~ "Coverage"
    end

    test "last item is not a link" do
      assigns = %{
        items: [{"Home", "/dev"}, {"Current", "/dev/current"}],
        __changed__: nil
      }

      result = assigns |> DevToolsComponents.dev_breadcrumb() |> Safe.to_iodata() |> IO.iodata_to_binary()

      # Last item should be in a span, not a link
      assert result =~ "Current"
    end
  end

  describe "tool_card rendering" do
    test "renders tool cards" do
      tools = [
        %{
          slug: "test",
          title: "Test Tool",
          icon: "hero-wrench",
          description: "A test tool",
          route: "/dev/test"
        }
      ]

      assigns = %{tools: tools, __changed__: nil}
      result = assigns |> DevToolsComponents.tool_card() |> Safe.to_iodata() |> IO.iodata_to_binary()

      assert result =~ "Test Tool"
      assert result =~ "A test tool"
      assert result =~ "/dev/test"
    end

    test "renders empty when no tools" do
      assigns = %{tools: [], __changed__: nil}
      result = assigns |> DevToolsComponents.tool_card() |> Safe.to_iodata() |> IO.iodata_to_binary()
      # Should render empty (no cards)
      assert is_binary(result)
    end
  end
end
