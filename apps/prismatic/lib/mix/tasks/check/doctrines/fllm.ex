# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Fllm do
  @moduledoc """
  FLLM (Flowbite LLM) design system CSS hygiene enforcement.

  Enforces CSS cleanliness to maintain Tailwind/Flowbite design system consistency:
  1. No inline CSS `style=` attributes (use Tailwind utility classes)
  2. No custom `<style>` blocks in templates (use Tailwind/Flowbite)
  3. No custom CSS class definitions in `.css` files (use Tailwind utilities)

  Note: This checker enforces CSS hygiene patterns. It does NOT verify that specific
  Flowbite components are used. Tailwind utility classes are the expected approach.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  # CSS files that are allowed to contain custom classes (vendor/config)
  @css_allowlist [
    "app.css",
    "tailwind.config",
    "fonts.css",
    "phoenix.css"
  ]

  @doc """
  Check the given list of files for FLLM CSS hygiene violations.

  Returns `:ok` if no violations found, or `{:violations, list}` with details.

  ## Examples

      iex> Mix.Tasks.Check.Doctrines.Fllm.check([], [])
      :ok
  """
  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, _opts) do
    # Filter template/LiveView files from input
    template_files =
      files
      |> Enum.filter(fn f ->
        String.ends_with?(f, ".heex") or
          (String.ends_with?(f, ".ex") and String.contains?(f, "/live/"))
      end)
      |> Enum.reject(&Helpers.excluded?/1)

    # Self-source CSS files (check.doctrines only passes .ex files)
    css_files =
      case Enum.filter(files, &String.ends_with?(&1, ".css")) do
        [] -> discover_css_files()
        found -> found
      end
      |> Enum.reject(&Helpers.excluded?/1)

    all_files = template_files ++ css_files

    if all_files == [] do
      :ok
    else
      all_files
      |> Enum.flat_map(&check_file/1)
      |> Helpers.to_result()
    end
  end

  defp discover_css_files do
    # Only scan source CSS files, not compiled bundles in priv/static
    Path.wildcard("apps/*/assets/css/**/*.css")
  end

  defp check_file(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :fllm) do
      []
    else
      if String.ends_with?(file, ".css") do
        check_custom_css_file(file, content)
      else
        List.flatten([
          check_inline_styles(file, content),
          check_non_tailwind_css(file, content)
        ])
      end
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
          "CUSTOM_CSS_BLOCK",
          "Custom <style> block. Use Tailwind/Flowbite classes instead.",
          :fllm,
          line
        )
      end)
    end
  end

  defp check_custom_css_file(file, content) do
    basename = Path.basename(file)

    if Enum.any?(@css_allowlist, &String.contains?(basename, &1)) do
      []
    else
      if Helpers.has_marker?(content, "/* FLLM:CUSTOM_CSS_OK */") do
        []
      else
        # Detect custom class definitions (not @tailwind, @apply, @layer, @import, or CSS vars)
        Helpers.scan_lines(
          content,
          ~r/^\s*\.[a-z][a-z0-9_-]+\s*\{/
        )
        |> Enum.map(fn {line, _} ->
          Helpers.violation(
            file,
            "CUSTOM_CSS_CLASS",
            "Custom CSS class definition. Use Tailwind utility classes or @apply. Exempt with /* FLLM:CUSTOM_CSS_OK */.",
            :fllm,
            line
          )
        end)
      end
    end
  end
end
