defmodule PrismaticWeb.Auth.LoginLive do
  @moduledoc """
  Modern Flowbite-based login screen with SSO support.

  Features:
  - Flowbite card design with proper spacing
  - SSO buttons for Google, GitHub, Microsoft
  - Loading states and spinners
  - Form validation with Flowbite error styling
  - Remember me checkbox
  - Forgot password link
  - Responsive design (mobile/tablet/desktop)
  - Dark mode support
  - ARIA labels and accessibility
  - Rate limiting and account lockout
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Accounts.AuthRateLimiter
  alias PrismaticWeb.Accounts.AccountLockout

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    form = to_form(%{"email" => "", "password" => "", "remember_me" => false})

    socket =
      socket
      |> assign(
        form: form,
        rate_limit_error: nil,
        account_locked: false,
        lockout_remaining_seconds: 0,
        errors: [],
        loading: false,
        show_password: false,
        sso_provider: nil
      )

    {:ok, socket}
  end

  @impl true
  def handle_event("toggle_password", _params, socket) do
    {:noreply, assign(socket, show_password: !socket.assigns.show_password)}
  end

  @impl true
  def handle_event("login", %{"email" => email, "password" => password, "remember_me" => remember_me}, socket) do
    ip = get_client_ip(socket)

    socket = assign(socket, loading: true, errors: [])

    case AuthRateLimiter.check_rate_limit(ip, email) do
      {:ok, :allowed} ->
        attempt_login(socket, ip, email, password, remember_me == "true")

      {:error, :rate_limited, retry_after} ->
        {:noreply,
         socket
         |> assign(loading: false)
         |> put_flash(
           :error,
           "Too many login attempts. Please try again in #{retry_after} seconds."
         )}
    end
  end

  @impl true
  def handle_event("sso_login", %{"provider" => provider}, socket) do
    {:noreply,
     socket
     |> assign(loading: true, sso_provider: provider)
     |> redirect(external: "/auth/#{provider}")}
  end

  @impl true
  def handle_info(:tick_lockout, socket) do
    if socket.assigns.lockout_remaining_seconds > 0 do
      Process.send_after(self(), :tick_lockout, 1000)

      {:noreply,
       assign(socket,
         lockout_remaining_seconds: socket.assigns.lockout_remaining_seconds - 1,
         account_locked: socket.assigns.lockout_remaining_seconds > 1
       )}
    else
      {:noreply, assign(socket, account_locked: false, lockout_remaining_seconds: 0)}
    end
  end

  defp attempt_login(socket, ip, email, password, remember_me) do
    case AccountLockout.check_lockout(email) do
      {:ok, :not_locked} ->
        do_login(socket, ip, email, password, remember_me)

      {:error, :locked, remaining_seconds} ->
        Process.send_after(self(), :tick_lockout, 1000)

        {:noreply,
         socket
         |> assign(
           loading: false,
           account_locked: true,
           lockout_remaining_seconds: remaining_seconds
         )
         |> put_flash(
           :error,
           "Account locked due to too many failed attempts. Try again in #{format_time(remaining_seconds)}."
         )}
    end
  end

  defp do_login(socket, ip, email, password, remember_me) do
    case Accounts.get_user_by_email_and_password(email, password) do
      {:ok, user} ->
        AuthRateLimiter.clear_attempts(ip, email)
        AccountLockout.clear_failed_attempts(email)

        {:noreply,
         socket
         |> assign(loading: false)
         |> put_flash(:info, "Welcome back!")
         |> redirect(to: ~p"/dashboard")}

      {:error, :invalid_credentials} ->
        AuthRateLimiter.record_failed_attempt(ip, email)
        AccountLockout.record_failed_attempt(email)

        {:noreply,
         socket
         |> assign(loading: false)
         |> put_flash(:error, "Invalid email or password")}

      {:error, :not_confirmed} ->
        {:noreply,
         socket
         |> assign(loading: false)
         |> put_flash(:error, "Please confirm your email address before logging in")}
    end
  end

  defp get_client_ip(socket) do
    case get_connect_info(socket, :peer_data) do
      %{address: address} -> :inet.ntoa(address) |> to_string()
      _ -> "unknown"
    end
  end

  defp format_time(seconds) when seconds < 60, do: "#{seconds} seconds"
  defp format_time(seconds), do: "#{div(seconds, 60)} minutes"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen flex items-center justify-center bg-gray-50 dark:bg-gray-900 px-4 sm:px-6 lg:px-8">
      <!-- Flowbite Card Container -->
      <div class="w-full max-w-md">
        <!-- Logo/Header Section -->
        <div class="text-center mb-8">
          <div class="inline-flex items-center justify-center w-16 h-16 mb-4 rounded-full bg-blue-100 dark:bg-blue-900">
            <svg
              class="w-10 h-10 text-blue-600 dark:text-blue-300"
              fill="currentColor"
              viewBox="0 0 20 20"
              xmlns="http://www.w3.org/2000/svg"
              aria-hidden="true"
            >
              <path d="M10 2a8 8 0 100 16 8 8 0 000-16zM8 11V7a2 2 0 114 0v4a2 2 0 11-4 0z" />
            </svg>
          </div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
            Welcome Back
          </h1>
          <p class="text-sm text-gray-500 dark:text-gray-400">
            Sign in to access your Prismatic dashboard
          </p>
        </div>

        <!-- Main Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-8">
          <!-- SSO Buttons Section -->
          <div class="space-y-3 mb-6">
            <!-- Google SSO Button -->
            <button
              type="button"
              phx-click="sso_login"
              phx-value-provider="google"
              disabled={@loading}
              class="w-full flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed transition-colors duration-200"
              aria-label="Sign in with Google"
            >
              <svg
                class="w-5 h-5 mr-2"
                viewBox="0 0 24 24"
                fill="currentColor"
                xmlns="http://www.w3.org/2000/svg"
              >
                <path
                  fill="#EA4335"
                  d="M5.26620003,9.76452941 C6.19878754,6.93863203 8.85444915,4.90909091 12,4.90909091 C13.6909091,4.90909091 15.2181818,5.50909091 16.4181818,6.49090909 L19.9090909,3 C17.7818182,1.14545455 15.0545455,0 12,0 C7.27006974,0 3.1977497,2.69829785 1.23999023,6.65002441 L5.26620003,9.76452941 Z"
                />
                <path
                  fill="#34A853"
                  d="M16.0407269,18.0125889 C14.9509167,18.7163016 13.5660892,19.0909091 12,19.0909091 C8.86648613,19.0909091 6.21911939,17.076871 5.27698177,14.2678769 L1.23746264,17.3349879 C3.19279051,21.2936293 7.26500293,24 12,24 C14.9328362,24 17.7353462,22.9573905 19.834192,20.9995801 L16.0407269,18.0125889 Z"
                />
                <path
                  fill="#4A90E2"
                  d="M19.834192,20.9995801 C22.0291676,18.9520994 23.4545455,15.903663 23.4545455,12 C23.4545455,11.2909091 23.3454545,10.5272727 23.1818182,9.81818182 L12,9.81818182 L12,14.4545455 L18.4363636,14.4545455 C18.1187732,16.013626 17.2662994,17.2212117 16.0407269,18.0125889 L19.834192,20.9995801 Z"
                />
                <path
                  fill="#FBBC05"
                  d="M5.27698177,14.2678769 C5.03832634,13.556323 4.90909091,12.7937589 4.90909091,12 C4.90909091,11.2182781 5.03443647,10.4668121 5.26620003,9.76452941 L1.23999023,6.65002441 C0.43658717,8.26043162 0,10.0753848 0,12 C0,13.9195484 0.444780743,15.7301709 1.23746264,17.3349879 L5.27698177,14.2678769 Z"
                />
              </svg>
              <%= if @loading and @sso_provider == "google" do %>
                <span class="inline-block w-4 h-4 border-2 border-gray-600 border-t-transparent rounded-full animate-spin ml-2"></span>
              <% else %>
                Continue with Google
              <% end %>
            </button>

            <!-- GitHub SSO Button -->
            <button
              type="button"
              phx-click="sso_login"
              phx-value-provider="github"
              disabled={@loading}
              class="w-full flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-gray-500 disabled:opacity-50 disabled:cursor-not-allowed transition-colors duration-200"
              aria-label="Sign in with GitHub"
            >
              <svg class="w-5 h-5 mr-2" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 0C4.477 0 0 4.477 0 10c0 4.42 2.865 8.17 6.839 9.49.5.092.682-.217.682-.482 0-.237-.008-.866-.013-1.7-2.782.603-3.369-1.342-3.369-1.342-.454-1.155-1.11-1.462-1.11-1.462-.908-.62.069-.608.069-.608 1.003.07 1.531 1.03 1.531 1.03.892 1.529 2.341 1.087 2.91.832.092-.647.35-1.088.636-1.338-2.22-.253-4.555-1.11-4.555-4.943 0-1.091.39-1.984 1.029-2.683-.103-.253-.446-1.27.098-2.647 0 0 .84-.269 2.75 1.025A9.578 9.578 0 0110 4.836c.85.004 1.705.114 2.504.336 1.909-1.294 2.747-1.025 2.747-1.025.546 1.377.203 2.394.1 2.647.64.699 1.028 1.592 1.028 2.683 0 3.842-2.339 4.687-4.566 4.935.359.309.678.919.678 1.852 0 1.336-.012 2.415-.012 2.743 0 .267.18.578.688.48C17.138 18.163 20 14.418 20 10c0-5.523-4.477-10-10-10z"
                  clip-rule="evenodd"
                />
              </svg>
              <%= if @loading and @sso_provider == "github" do %>
                <span class="inline-block w-4 h-4 border-2 border-gray-600 border-t-transparent rounded-full animate-spin ml-2"></span>
              <% else %>
                Continue with GitHub
              <% end %>
            </button>

            <!-- Microsoft SSO Button -->
            <button
              type="button"
              phx-click="sso_login"
              phx-value-provider="microsoft"
              disabled={@loading}
              class="w-full flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed transition-colors duration-200"
              aria-label="Sign in with Microsoft"
            >
              <svg class="w-5 h-5 mr-2" viewBox="0 0 23 23" fill="none">
                <path fill="#f25022" d="M0 0h10.94v10.94H0z" />
                <path fill="#00a4ef" d="M12.06 0H23v10.94H12.06z" />
                <path fill="#7fba00" d="M0 12.06h10.94V23H0z" />
                <path fill="#ffb900" d="M12.06 12.06H23V23H12.06z" />
              </svg>
              <%= if @loading and @sso_provider == "microsoft" do %>
                <span class="inline-block w-4 h-4 border-2 border-gray-600 border-t-transparent rounded-full animate-spin ml-2"></span>
              <% else %>
                Continue with Microsoft
              <% end %>
            </button>
          </div>

          <!-- Divider -->
          <div class="relative mb-6">
            <div class="absolute inset-0 flex items-center">
              <div class="w-full border-t border-gray-300 dark:border-gray-600"></div>
            </div>
            <div class="relative flex justify-center text-sm">
              <span class="px-2 bg-white dark:bg-gray-800 text-gray-500 dark:text-gray-400">
                Or continue with email
              </span>
            </div>
          </div>

          <!-- Login Form -->
          <.form for={@form} phx-submit="login" class="space-y-5">
            <!-- Account Locked Alert -->
            <%= if @account_locked do %>
              <div
                class="flex p-4 mb-4 text-sm text-red-800 border border-red-300 rounded-lg bg-red-50 dark:bg-gray-800 dark:text-red-400 dark:border-red-800"
                role="alert"
                aria-live="polite"
              >
                <svg
                  class="flex-shrink-0 inline w-5 h-5 mr-3"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="sr-only">Danger</span>
                <div>
                  <span class="font-medium">Account Locked!</span>
                  Too many failed attempts. Try again in <%= format_time(@lockout_remaining_seconds) %>.
                </div>
              </div>
            <% end %>

            <!-- Email Input -->
            <div>
              <label
                for="email"
                class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
              >
                Your email
              </label>
              <input
                type="email"
                name="email"
                id="email"
                value={@form[:email].value}
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                placeholder="name@company.com"
                required
                autocomplete="email"
                aria-label="Email address"
                aria-required="true"
                disabled={@loading or @account_locked}
              />
            </div>

            <!-- Password Input -->
            <div>
              <label
                for="password"
                class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
              >
                Your password
              </label>
              <div class="relative">
                <input
                  type={if @show_password, do: "text", else: "password"}
                  name="password"
                  id="password"
                  value={@form[:password].value}
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 pr-10 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                  placeholder="••••••••"
                  required
                  autocomplete="current-password"
                  aria-label="Password"
                  aria-required="true"
                  disabled={@loading or @account_locked}
                />
                <button
                  type="button"
                  phx-click="toggle_password"
                  class="absolute inset-y-0 right-0 flex items-center pr-3 text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-200"
                  aria-label={if @show_password, do: "Hide password", else: "Show password"}
                >
                  <%= if @show_password do %>
                    <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M13.875 18.825A10.05 10.05 0 0112 19c-4.478 0-8.268-2.943-9.543-7a9.97 9.97 0 011.563-3.029m5.858.908a3 3 0 114.243 4.243M9.878 9.878l4.242 4.242M9.88 9.88l-3.29-3.29m7.532 7.532l3.29 3.29M3 3l3.59 3.59m0 0A9.953 9.953 0 0112 5c4.478 0 8.268 2.943 9.543 7a10.025 10.025 0 01-4.132 5.411m0 0L21 21"
                      />
                    </svg>
                  <% else %>
                    <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                      />
                    </svg>
                  <% end %>
                </button>
              </div>
            </div>

            <!-- Remember Me & Forgot Password -->
            <div class="flex items-center justify-between">
              <div class="flex items-start">
                <div class="flex items-center h-5">
                  <input
                    id="remember_me"
                    name="remember_me"
                    type="checkbox"
                    value="true"
                    class="w-4 h-4 border border-gray-300 rounded bg-gray-50 focus:ring-3 focus:ring-blue-300 dark:bg-gray-700 dark:border-gray-600 dark:focus:ring-blue-600 dark:ring-offset-gray-800"
                    aria-label="Remember me"
                    disabled={@loading or @account_locked}
                  />
                </div>
                <label
                  for="remember_me"
                  class="ml-2 text-sm font-medium text-gray-900 dark:text-gray-300"
                >
                  Remember me
                </label>
              </div>
              <a
                href="/forgot-password"
                class="text-sm text-blue-600 hover:underline dark:text-blue-500"
              >
                Forgot password?
              </a>
            </div>

            <!-- Submit Button -->
            <button
              type="submit"
              disabled={@loading or @account_locked}
              class="w-full text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center transition-colors duration-200"
              aria-label="Sign in"
            >
              <%= if @loading and !@sso_provider do %>
                <svg
                  class="animate-spin -ml-1 mr-3 h-5 w-5 text-white"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                  aria-hidden="true"
                >
                  <circle
                    class="opacity-25"
                    cx="12"
                    cy="12"
                    r="10"
                    stroke="currentColor"
                    stroke-width="4"
                  >
                  </circle>
                  <path
                    class="opacity-75"
                    fill="currentColor"
                    d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                  >
                  </path>
                </svg>
                Signing in...
              <% else %>
                Sign in to your account
              <% end %>
            </button>
          </.form>

          <!-- Sign Up Link -->
          <div class="mt-6 text-sm text-center text-gray-500 dark:text-gray-400">
            Don't have an account yet?
            <a
              href="/register"
              class="font-medium text-blue-600 hover:underline dark:text-blue-500"
            >
              Sign up
            </a>
          </div>
        </div>

        <!-- Footer -->
        <div class="mt-8 text-center text-xs text-gray-500 dark:text-gray-400">
          <p>
            Protected by enterprise-grade security
          </p>
          <p class="mt-2">
            © 2025 Prismatic Platform. All rights reserved.
          </p>
          <p class="mt-2">
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
              v<%= Application.spec(:prismatic, :vsn) %>
            </span>
          </p>
        </div>
      </div>
    </div>
    """
  end
end
