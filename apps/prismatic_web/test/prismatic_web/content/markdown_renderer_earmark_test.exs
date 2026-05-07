defmodule PrismaticWeb.Content.MarkdownRendererEarmarkTest do
  @moduledoc """
  Regression: `process_markdown/2` was passing `:math` and `:pure_html` to
  `Earmark.as_html!/2`. Earmark 1.4.48 doesn't recognise either option, so
  every render produced two `<no file>:0: warning: Unrecognized option ...`
  lines on stderr (one per option, per render — quickly drowned the logs
  during glossary/blog page renders).

  This test renders a small markdown document and asserts that no
  unrecognized-option output reaches the captured IO. If anyone re-introduces
  unsupported options, the test fails immediately.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias PrismaticWeb.Content.MarkdownRenderer

  test "render/2 emits no Earmark 'Unrecognized option' warnings" do
    markdown = """
    # Heading

    Some **paragraph** with `code` and a [link](https://example.com).

    - one
    - two
    """

    parent = self()

    captured =
      capture_io(:stderr, fn ->
        send(parent, {:result, MarkdownRenderer.render(markdown, theme: :default)})
      end)

    result =
      receive do
        {:result, value} -> value
      after
        0 -> :no_result
      end

    case result do
      {:ok, _html} -> :ok
      {:error, _} = err -> flunk("render/2 returned #{inspect(err)}")
      other -> flunk("render/2 returned unexpected shape: #{inspect(other)}")
    end

    refute captured =~ "Unrecognized option",
           "Earmark logged unrecognized options:\n#{captured}"
  end
end
