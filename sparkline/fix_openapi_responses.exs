#!/usr/bin/env elixir

# Script to fix OpenApiSpex response format in all controllers
# Converts keyword list format to proper map format with HTTP status codes

defmodule OpenApiResponseFixer do
  @status_mappings %{
    "ok:" => "200 =>",
    "created:" => "201 =>",
    "accepted:" => "202 =>",
    "no_content:" => "204 =>",
    "bad_request:" => "400 =>",
    "unauthorized:" => "401 =>",
    "payment_required:" => "402 =>",
    "forbidden:" => "403 =>",
    "not_found:" => "404 =>",
    "conflict:" => "409 =>",
    "unprocessable_entity:" => "422 =>",
    "internal_server_error:" => "500 =>"
  }

  def fix_all_controllers do
    controllers = [
      "lib/sparkline_web/controllers/api/v1/billing_controller.ex",
      "lib/sparkline_web/controllers/api/v1/auth_controller.ex",
      "lib/sparkline_web/controllers/api/v1/user_controller.ex",
      "lib/sparkline_web/controllers/api/v1/analysis_controller.ex",
      "lib/sparkline_web/controllers/api/v1/dev_controller.ex",
      "lib/sparkline_web/controllers/api/v1/dev/billing_sandbox_controller.ex"
    ]

    IO.puts("🔧 OpenAPI Response Format Fixer")
    IO.puts("=================================\n")

    for controller <- controllers do
      IO.puts("Processing: #{controller}")
      fix_controller(controller)
    end

    IO.puts("\n✅ All controllers processed!")
    IO.puts("\nNext steps:")
    IO.puts("1. Review the changes with: git diff")
    IO.puts("2. Run tests: mix test")
    IO.puts("3. Start server: mix phx.server")
    IO.puts("4. Check Swagger UI: http://localhost:4000/api/swaggerui")
  end

  def fix_controller(path) do
    if File.exists?(path) do
      # Read the file
      content = File.read!(path)

      # Count instances before fix
      before_count = count_keyword_responses(content)

      # Apply fixes
      fixed_content =
        content
        |> fix_response_format()
        |> fix_status_codes()
        |> fix_closing_brackets()

      # Count instances after fix
      after_count = count_keyword_responses(fixed_content)

      # Write back only if changes were made
      if fixed_content != content do
        # Create backup
        File.write!("#{path}.backup", content)

        # Write fixed content
        File.write!(path, fixed_content)

        IO.puts("  ✅ Fixed #{before_count} instances (backup saved as #{path}.backup)")
      else
        IO.puts("  ⏭️  No changes needed")
      end
    else
      IO.puts("  ❌ File not found: #{path}")
    end
  end

  defp fix_response_format(content) do
    # Convert responses: [ to responses: %{
    String.replace(content, ~r/responses:\s*\[/, "responses: %{")
  end

  defp fix_status_codes(content) do
    # Replace atom keys with HTTP status codes
    Enum.reduce(@status_mappings, content, fn {atom_key, status_code}, acc ->
      # Match both with and without spaces
      acc
      |> String.replace(~r/\s+#{Regex.escape(atom_key)}/, " #{status_code}")
      |> String.replace(~r/^\s*#{Regex.escape(atom_key)}/m, "    #{status_code}")
    end)
  end

  defp fix_closing_brackets(content) do
    # This is tricky - we need to find the closing bracket of responses
    # and convert ] to }

    lines = String.split(content, "\n")

    fixed_lines = fix_lines(lines, false, [])

    Enum.join(fixed_lines, "\n")
  end

  defp fix_lines([], _in_responses, acc), do: Enum.reverse(acc)

  defp fix_lines([line | rest], in_responses, acc) do
    cond do
      # Start of responses block
      String.contains?(line, "responses: %{") ->
        fix_lines(rest, true, [line | acc])

      # End of responses block - look for closing bracket at correct indentation
      in_responses and Regex.match?(~r/^\s{2,4}\]/, line) ->
        # Replace ] with }
        fixed_line = String.replace(line, ~r/\]/, "}")
        fix_lines(rest, false, [fixed_line | acc])

      # Still in responses block
      in_responses ->
        fix_lines(rest, true, [line | acc])

      # Not in responses block
      true ->
        fix_lines(rest, false, [line | acc])
    end
  end

  defp count_keyword_responses(content) do
    Regex.scan(~r/responses:\s*\[/, content) |> length()
  end
end

# Run the fixer
OpenApiResponseFixer.fix_all_controllers()
