# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Fllm do
  @moduledoc """
  FLLM (Flowbite LLM) design system doctrine enforcement.

  Validates: Flowbite component patterns in HEEx templates,
  no custom CSS that violates design system, Tailwind utility usage.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, _opts) do
    heex_files =
      files
      |> Enum.filter(fn f ->
        String.ends_with?(f, ".heex") or
          (String.ends_with?(f, ".ex") and String.contains?(f, "/live/"))
      end)
      |> Enum.reject(&Helpers.excluded?/1)

    if heex_files == [] do
      :ok
    else
      heex_files
      |> Enum.flat_map(&check_file/1)
      |> Helpers.to_result()
    end
  end

  defp check_file(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :fllm) do
      []
    else
      List.flatten([
        check_inline_styles(file, content),
        check_non_tailwind_css(file, content)
      ])
    end
  end

  defp check_inline_styles(file, content) do
    if Helpers.has_marker?(content, "# FLLM:INLINE_OK") do
      []
    else
      Helpers.scan_lines(
        content,
        ~r/style="[^"]*(?:background|color|font|margin|padding|width|height)/
      )
      |> Enum.map(fn {line, _} ->
        Helpers.violation(
          file,
          "INLINE_STYLE",
          "Inline CSS style detected. Use Tailwind utility classes.",
          :fllm,
          line
        )
      end)
    end
  end

  defp check_non_tailwind_css(file, content) do
    if Helpers.has_marker?(content, "# FLLM:CSS_OK") do
      []
    else
      Helpers.scan_lines(content, ~r/<style>|<style\s/)
      |> Enum.map(fn {line, _} ->
        Helpers.violation(
          file,
          "CUSTOM_CSS",
          "Custom <style> block. Use Tailwind/Flowbite classes instead.",
          :fllm,
          line
        )
      end)
    end
  end
end
