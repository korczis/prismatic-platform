defmodule PrismaticWeb.Auth.LoginLive do
  @moduledoc """
  LiveView for user authentication with comprehensive security features:
  - IP-based rate limiting (prevents brute-force attacks)
  - Account lockout mechanism (secondary defense layer)
  - User-friendly error messages with countdown timers
  - Accessible design with WCAG compliance
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.AccountLockout
  alias PrismaticWeb.Security.AuthRateLimiter

  # Redirect if already authenticated
  on_mount {PrismaticWeb.AuthHooks, :redirect_if_authenticated}

  def mount(_params, _session, socket) do
    form = to_form(%{"email" => "", "password" => ""})

    socket =
      socket
      |> assign(
        form: form,
        rate_limit_error: nil,
        account_locked: false,
        locked_until: nil,
        show_forgot_password: false
      )
      |> assign_new(:page_title, fn -> "Sign In" end)

    {:ok, socket}
  end

  def handle_event("validate", %{"email" => email, "password" => password}, socket) do
    form = to_form(%{"email" => email, "password" => password})
    {:noreply, assign(socket, form: form, rate_limit_error: nil, account_locked: false)}
  end

  def handle_event("login", %{"email" => email, "password" => password}, socket) do
    # Get client IP address
    ip = get_client_ip(socket)

    # Check rate limit BEFORE attempting authentication
    case AuthRateLimiter.check_rate_limit(ip, email) do
      {:ok, :allowed} ->
        # Rate limit OK, proceed with authentication
        attempt_login(socket, ip, email, password)

      {:error, :rate_limited, retry_after} ->
        # Rate limit exceeded
        error_message = format_rate_limit_error(retry_after)
        unlock_time = DateTime.add(DateTime.utc_now(), retry_after, :second)

        form = to_form(%{"email" => email, "password" => password}, 
          errors: [email: error_message]
        )
        {:noreply, assign(socket, 
          form: form, 
          rate_limit_error: retry_after,
          locked_until: unlock_time,
          show_forgot_password: true
        )}
    end
  end

  defp attempt_login(socket, ip, email, password) do
    case Accounts.get_user_by_email_and_password(email, password) do
      {:ok, user} ->
        # Check account lockout AFTER authentication (only for valid users)
        if AccountLockout.account_locked?(user) do
          handle_locked_account(socket, user, email)
        else
          handle_successful_login(socket, user, ip, email)
        end

      {:error, _reason} ->
        # Failed login - record both rate limit and account-based attempts
        AuthRateLimiter.record_failed_attempt(ip, email)

        # Record failed attempt on user account if it exists
        if user = Accounts.get_user_by_email(email) do
          AccountLockout.record_failed_login(user)
        end

        form = to_form(%{"email" => email, "password" => password},
          errors: [email: "Invalid email or password"]
        )
        {:noreply, assign(socket, form: form, rate_limit_error: nil)}
    end
  end

  defp handle_successful_login(socket, user, ip, email) do
    # Clear all security restrictions
    AuthRateLimiter.clear_rate_limit(ip, email)
    AccountLockout.clear_failed_logins(user)

    # Generate proper Phoenix session token
    token = Accounts.generate_user_session_token(user)

    # Store token in LiveView session
    socket = Phoenix.LiveView.put_session(socket, :user_token, token)

    # Navigate to dashboard
    {:noreply, push_navigate(socket, to: "/dashboard")}
  end

  defp handle_locked_account(socket, user, email) do
    case AccountLockout.time_until_unlock(user) do
      {:ok, seconds} ->
        error_message = format_lockout_error(seconds)
        unlock_time = DateTime.add(DateTime.utc_now(), seconds, :second)

        form = to_form(%{"email" => email, "password" => ""},
          errors: [email: error_message]
        )

        {:noreply, assign(socket,
          form: form,
          account_locked: true,
          locked_until: unlock_time,
          show_forgot_password: true
        )}

      {:error, :not_locked} ->
        # Race condition: account was just unlocked
        # Allow them to try again
        form = to_form(%{"email" => email, "password" => ""},
          errors: [email: "Please try logging in again"]
        )
        {:noreply, assign(socket, form: form)}
    end
  end

  defp get_client_ip(socket) do
    # Extract IP from socket connection
    case get_connect_info(socket, :peer_data) do
      %{address: address} ->
        address
        |> :inet.ntoa()
        |> to_string()

      _ ->
        # Fallback to a default value
        "unknown"
    end
  end

  defp format_rate_limit_error(retry_after) when retry_after > 0 do
    cond do
      retry_after >= 3600 ->
        hours = div(retry_after, 3600)
        "Too many login attempts. Try again in #{hours} hour#{if hours > 1, do: "s", else: ""}."

      retry_after >= 60 ->
        minutes = div(retry_after, 60)
        "Too many login attempts. Try again in #{minutes} minute#{if minutes > 1, do: "s", else: ""}."

      true ->
        "Too many login attempts. Try again in #{retry_after} seconds."
    end
  end

  defp format_rate_limit_error(_), do: "Too many login attempts. Try again later."

  defp format_lockout_error(seconds) when seconds > 0 do
    cond do
      seconds >= 3600 ->
        hours = div(seconds, 3600)
        minutes = div(rem(seconds, 3600), 60)
        time_str = if minutes > 0 do
          "#{hours}h #{minutes}m"
        else
          "#{hours} hour#{if hours > 1, do: "s", else: ""}"
        end
        "Account locked due to failed login attempts. Will unlock in #{time_str}."

      seconds >= 60 ->
        minutes = div(seconds, 60)
        "Account locked due to failed login attempts. Will unlock in #{minutes} minute#{if minutes > 1, do: "s", else: ""}."

      true ->
        "Account locked due to failed login attempts. Will unlock in #{seconds} seconds."
    end
  end

  defp format_lockout_error(_), do: "Account locked. Please try again later."

  def render(assigns) do
    ~H"""
    <div class="flex items-center justify-center min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-md w-full space-y-8 p-8">
        <div>
          <h2 class="mt-6 text-center text-3xl font-extrabold text-gray-900 dark:text-white">
            Sign in to your account
          </h2>
        </div>

        <%!-- Account Locked Alert --%>
        <%= if @account_locked && @locked_until do %>
          <div class="bg-red-50 dark:bg-red-900/20 border border-red-400 dark:border-red-700 text-red-800 dark:text-red-200 px-4 py-3 rounded-lg" role="alert">
            <div class="flex items-start">
              <svg class="w-5 h-5 mt-0.5 mr-3" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 1.944A11.954 11.954 0 012.166 5C2.056 5.649 2 6.319 2 7c0 5.225 3.34 9.67 8 11.317C14.66 16.67 18 12.225 18 7c0-.682-.057-1.35-.166-2.001A11.954 11.954 0 0110 1.944zM11 14a1 1 0 11-2 0 1 1 0 012 0zm0-7a1 1 0 10-2 0v3a1 1 0 102 0V7z" clip-rule="evenodd" />
              </svg>
              <div>
                <p class="font-bold">Account Temporarily Locked</p>
                <p class="text-sm mt-1">
                  Too many failed login attempts. Your account will unlock in:
                </p>
                <p class="text-lg font-mono mt-2" 
                   phx-hook="CountdownTimer" 
                   id="lockout-timer"
                   data-unlock-time={DateTime.to_iso8601(@locked_until)}>
                  Loading...
                </p>
              </div>
            </div>
          </div>
        <% end %>

        <%!-- Rate Limit Alert --%>
        <%= if @rate_limit_error && @locked_until do %>
          <div class="bg-yellow-50 dark:bg-yellow-900/20 border border-yellow-400 dark:border-yellow-700 text-yellow-800 dark:text-yellow-200 px-4 py-3 rounded-lg" role="alert">
            <div class="flex items-start">
              <svg class="w-5 h-5 mt-0.5 mr-3" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd" />
              </svg>
              <div>
                <p class="font-bold">Too Many Attempts</p>
                <p class="text-sm mt-1">
                  Please wait before trying again:
                </p>
                <p class="text-lg font-mono mt-2" 
                   phx-hook="CountdownTimer" 
                   id="rate-limit-timer"
                   data-unlock-time={DateTime.to_iso8601(@locked_until)}>
                  Loading...
                </p>
              </div>
            </div>
          </div>
        <% end %>

        <.form
          for={@form}
          id="login-form"
          phx-submit="login"
          phx-change="validate"
          class="mt-8 space-y-6"
        >
          <div class="space-y-4">
            <div>
              <.input 
                field={@form[:email]} 
                type="email" 
                label="Email" 
                required 
                autocomplete="email"
                disabled={@account_locked || @rate_limit_error}
                class="dark:bg-gray-800 dark:border-gray-700 dark:text-white"
              />
            </div>
            <div>
              <.input 
                field={@form[:password]} 
                type="password" 
                label="Password" 
                required 
                autocomplete="current-password"
                disabled={@account_locked || @rate_limit_error}
                class="dark:bg-gray-800 dark:border-gray-700 dark:text-white"
              />
            </div>
          </div>

          <div>
            <.button 
              type="submit" 
              class="w-full"
              disabled={@account_locked || @rate_limit_error}
            >
              Sign in
            </.button>
          </div>

          <%= if @show_forgot_password do %>
            <div class="text-center mt-4">
              <a href="/auth/forgot-password" 
                 class="text-sm font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400 dark:hover:text-blue-300">
                Forgot your password?
              </a>
            </div>
          <% end %>
        </.form>

        <div class="mt-6 text-center">
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Don't have an account?
            <a href="/auth/register" class="font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400 dark:hover:text-blue-300">
              Sign up
            </a>
          </p>
        </div>
      </div>
    </div>
    """
  end
end
