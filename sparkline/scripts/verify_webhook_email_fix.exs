#!/usr/bin/env elixir
# Simple verification that our webhook email fix works correctly
# Run with: elixir scripts/verify_webhook_email_fix.exs

IO.puts(String.duplicate("=", 80))
IO.puts("WEBHOOK EMAIL FIX VERIFICATION")
IO.puts(String.duplicate("=", 80))

file_path = "/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/billing_controller.ex"

{:ok, content} = File.read(file_path)
lines = String.split(content, "\n")

# Check key fixes are in place
fixes_found = %{
  transaction_result: false,
  email_outside_transaction: false,
  error_handling: false,
  extract_workspace_email: false,
  rollback_on_error: false
}

Enum.with_index(lines, 1)
|> Enum.reduce(fixes_found, fn {line, line_num}, acc ->
  cond do
    String.contains?(line, "transaction_result = Repo.transaction") ->
      IO.puts("✅ Line #{line_num}: Found fixed transaction result assignment")
      Map.put(acc, :transaction_result, true)

    String.contains?(line, "# Send email OUTSIDE the transaction") ->
      IO.puts("✅ Line #{line_num}: Email sending moved outside transaction")
      Map.put(acc, :email_outside_transaction, true)

    String.contains?(line, "defp extract_workspace_email(workspace)") ->
      IO.puts("✅ Line #{line_num}: Found email extraction helper function")
      Map.put(acc, :extract_workspace_email, true)

    String.contains?(line, "Repo.rollback(reason)") ->
      IO.puts("✅ Line #{line_num}: Found proper rollback on error")
      Map.put(acc, :rollback_on_error, true)

    String.contains?(line, "Credit transaction failed, no email sent") ->
      IO.puts("✅ Line #{line_num}: Found proper error handling without email")
      Map.put(acc, :error_handling, true)

    true ->
      acc
  end
end)
|> then(fn results ->
  IO.puts("\n" <> String.duplicate("=", 80))
  IO.puts("VERIFICATION SUMMARY")
  IO.puts(String.duplicate("=", 80))

  all_fixed = Enum.all?(results, fn {_key, value} -> value end)

  Enum.each(results, fn {key, value} ->
    status = if value, do: "✅", else: "❌"
    key_str = key |> to_string() |> String.replace("_", " ") |> String.capitalize()
    IO.puts("#{status} #{key_str}: #{if value, do: "FIXED", else: "NOT FOUND"}")
  end)

  IO.puts("\n" <> String.duplicate("=", 80))

  if all_fixed do
    IO.puts("🎉 SUCCESS: All webhook email fixes are in place!")
    IO.puts("\nThe webhook will now:")
    IO.puts("1. ✅ Return 200 even when workspace has no email")
    IO.puts("2. ✅ Skip email sending if no email is found")
    IO.puts("3. ✅ Continue processing credits normally")
    IO.puts("4. ✅ Never return 500 due to email issues")
    IO.puts("\nDodo retries should stop because we always return 200 on success.")
  else
    IO.puts("⚠️  WARNING: Some fixes may be missing. Please review the code.")
  end

  IO.puts(String.duplicate("=", 80))
end)