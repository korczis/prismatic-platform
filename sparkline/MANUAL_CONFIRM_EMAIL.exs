#!/usr/bin/env elixir

# Manual script to send confirmation email to existing user
# Run in production: fly ssh console --app sparkline
# Then: ./bin/sparkline remote
# In IEx, paste this code:

user = Sparkline.Auth.get_user_by_email("linh.nguyen@futuretics.com")

if user do
  IO.puts("User found: #{user.email}")
  IO.puts("Confirmed at: #{inspect(user.confirmed_at)}")

  if user.confirmed_at do
    IO.puts("User already confirmed!")
  else
    # Generate confirmation token
    {encoded_token, user_token} = Sparkline.Auth.UserToken.build_email_token(user, "confirm")

    # Save token to database
    case Sparkline.Repo.insert(user_token) do
      {:ok, _token} ->
        IO.puts("Token created successfully")

        # Build confirmation URL
        base_url = "https://sparkline.fly.dev"
        confirmation_url = "#{base_url}/api/v1/auth/confirm?token=#{encoded_token}"

        IO.puts("\n=== MANUAL CONFIRMATION URL ===")
        IO.puts(confirmation_url)
        IO.puts("===============================\n")

        # Send confirmation email
        case Sparkline.Auth.deliver_user_confirmation_instructions(
               user,
               fn _token -> confirmation_url end
             ) do
          {:ok, _email} ->
            IO.puts("✅ Confirmation email sent successfully to #{user.email}")
            IO.puts("Check your inbox and spam folder!")

          {:error, reason} ->
            IO.puts("❌ Failed to send email: #{inspect(reason)}")
            IO.puts("But you can still use the URL above to confirm manually")
        end

      {:error, reason} ->
        IO.puts("Failed to create token: #{inspect(reason)}")
    end
  end
else
  IO.puts("User not found!")
end
