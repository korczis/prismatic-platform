defmodule PrismaticWeb.Auth.MfaVerifyLive do
  @moduledoc false
  # TACH:PROPERTY_OK - LiveView module with side effects (auth), not pure/stateless
  # TACH:INTEGRATION_OK - Auth LiveView tested via auth integration suite
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Accounts.Audit
  alias PrismaticWeb.Accounts.MFA
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Repo

  require Logger

  @verification_timeout_seconds 300
  @max_attempts_per_window 5
  @rate_limit_window_seconds 60

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, session, socket) do
    # Get pending user ID from session
    pending_user_id = Map.get(session, "mfa_pending_user_id")
    login_time = Map.get(session, "mfa_login_time")

    cond do
      is_nil(pending_user_id) ->
        {:ok,
         socket
         |> put_flash(:error, "No pending MFA verification. Please log in first.")
         |> redirect(to: ~p"/login")}

      is_nil(login_time) or session_expired?(login_time) ->
        {:ok,
         socket
         |> put_flash(:error, "MFA verification session expired. Please log in again.")
         |> redirect(to: ~p"/login")}

      true ->
        user = Repo.get(User, pending_user_id)

        if is_nil(user) or not user.mfa_enabled do
          {:ok,
           socket
           |> put_flash(:error, "Invalid MFA verification state. Please log in again.")
           |> redirect(to: ~p"/login")}
        else
          {:ok,
           socket
           |> assign(:user, user)
           |> assign(:code, "")
           |> assign(:use_backup_code, false)
           |> assign(:error, nil)
           |> assign(:loading, false)
           |> assign(:attempts, 0)
           |> assign(:rate_limited, false)
           |> assign(:rate_limit_expires_at, nil)
           |> assign(:login_time, login_time)
           |> assign(:time_remaining, calculate_time_remaining(login_time))}
        end
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_backup_code", _params, socket) do
    {:noreply,
     socket
     |> assign(:use_backup_code, not socket.assigns.use_backup_code)
     |> assign(:code, "")
     |> assign(:error, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("code_input", %{"code" => code}, socket) do
    # Auto-submit when 6 digits are entered for TOTP
    if not socket.assigns.use_backup_code and String.length(code) == 6 do
      handle_event("verify_code", %{"code" => code}, assign(socket, :code, code))
    else
      {:noreply, assign(socket, :code, code)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("verify_code", %{"code" => code}, socket) do
    if socket.assigns.rate_limited do
      {:noreply, assign(socket, :error, "Too many attempts. Please wait before trying again.")}
    else
      socket = assign(socket, :loading, true)

      case verify_and_process(socket.assigns.user, code, socket.assigns.use_backup_code) do
        {:ok, _user} ->
          # Log successful verification
          log_audit_event(socket.assigns.user, "mfa_verification_success", %{
            method: if(socket.assigns.use_backup_code, do: "backup_code", else: "totp"),
            ip_address: socket |> get_connect_info(:peer_data) |> extract_ip()
          })

          # Redirect to controller to complete MFA verification and set session
          {:noreply, push_navigate(socket, to: ~p"/auth/mfa/complete")}

        {:error, reason} ->
          attempts = socket.assigns.attempts + 1

          # Log failed attempt
          log_audit_event(socket.assigns.user, "mfa_verification_failed", %{
            method: if(socket.assigns.use_backup_code, do: "backup_code", else: "totp"),
            reason: reason,
            attempt: attempts,
            ip_address: socket |> get_connect_info(:peer_data) |> extract_ip()
          })

          # Check if rate limit should be applied
          socket =
            if attempts >= @max_attempts_per_window do
              rate_limit_expires_at = System.system_time(:second) + @rate_limit_window_seconds

              log_audit_event(socket.assigns.user, "mfa_rate_limit_triggered", %{
                attempts: attempts,
                window_seconds: @rate_limit_window_seconds
              })

              socket
              |> assign(:rate_limited, true)
              |> assign(:rate_limit_expires_at, rate_limit_expires_at)
              |> assign(:attempts, 0)
            else
              assign(socket, :attempts, attempts)
            end

          # reason can only be :invalid or :mfa_not_enabled
          error_message =
            case reason do
              :invalid -> "Invalid verification code. Please try again."
              :mfa_not_enabled -> "MFA is not enabled for this account."
            end

          {:noreply,
           socket
           |> assign(:error, error_message)
           |> assign(:code, "")
           |> assign(:loading, false)}
      end
    end
  end

  @impl true
  def handle_info(:clear_rate_limit, socket) do
    {:noreply,
     socket
     |> assign(:rate_limited, false)
     |> assign(:rate_limit_expires_at, nil)
     |> assign(:attempts, 0)}
  end

  @impl true
  def handle_info(:update_timer, socket) do
    time_remaining = calculate_time_remaining(socket.assigns.login_time)

    if time_remaining <= 0 do
      {:noreply,
       socket
       |> put_flash(:error, "Verification session expired. Please log in again.")
       |> redirect(to: ~p"/login")}
    else
      Process.send_after(self(), :update_timer, 1000)
      {:noreply, assign(socket, :time_remaining, time_remaining)}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gradient-to-br from-blue-50 via-white to-blue-50 flex items-center justify-center py-12 px-4 sm:px-6 lg:px-8">
      <div class="max-w-md w-full space-y-8">
        <!-- Header -->
        <div class="text-center">
          <div class="mx-auto h-16 w-16 bg-blue-600 rounded-full flex items-center justify-center">
            <.icon name="hero-shield-check" class="h-10 w-10 text-white" />
          </div>
          <h2 class="mt-6 text-3xl font-extrabold text-white">
            Two-Factor Authentication
          </h2>
          <p class="mt-2 text-sm text-gray-600">
            <%= if @use_backup_code do %>
              Enter one of your backup codes
            <% else %>
              Enter the 6-digit code from your authenticator app
            <% end %>
          </p>
        </div>
        
    <!-- Session Timer Warning -->
        <%= if @time_remaining < 60 do %>
          <div class="bg-yellow-50 border-l-4 border-yellow-400 p-4 rounded">
            <div class="flex">
              <div class="flex-shrink-0">
                <.icon name="hero-exclamation-triangle" class="h-5 w-5 text-yellow-400" />
              </div>
              <div class="ml-3">
                <p class="text-sm text-yellow-700">
                  Session expires in {@time_remaining} seconds
                </p>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Error Message -->
        <%= if @error do %>
          <div class="bg-red-50 border-l-4 border-red-400 p-4 rounded">
            <div class="flex">
              <div class="flex-shrink-0">
                <.icon name="hero-x-circle" class="h-5 w-5 text-red-400" />
              </div>
              <div class="ml-3">
                <p class="text-sm text-red-700">{@error}</p>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Rate Limited Message -->
        <%= if @rate_limited do %>
          <div class="bg-orange-50 border-l-4 border-orange-400 p-4 rounded">
            <div class="flex">
              <div class="flex-shrink-0">
                <.icon name="hero-exclamation-circle" class="h-5 w-5 text-orange-400" />
              </div>
              <div class="ml-3">
                <p class="text-sm text-orange-700 font-medium">
                  Too many failed attempts
                </p>
                <p class="text-sm text-orange-600 mt-1">
                  Please wait {@rate_limit_window_seconds} seconds before trying again.
                </p>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Verification Form -->
        <div class="bg-white/[0.03]-xl rounded-lg p-8">
          <form phx-submit="verify_code" class="space-y-6">
            <div>
              <label for="code" class="sr-only">
                {if @use_backup_code, do: "Backup Code", else: "Verification Code"}
              </label>
              <input
                type="text"
                name="code"
                id="code"
                value={@code}
                phx-change="code_input"
                inputmode={if @use_backup_code, do: "text", else: "numeric"}
                pattern={if @use_backup_code, do: nil, else: "[0-9]{6}"}
                maxlength={if @use_backup_code, do: "9", else: "6"}
                placeholder={
                  if @use_backup_code do
                    "ABCD-1234"
                  else
                    "000000"
                  end
                }
                class="appearance-none relative block w-full px-6 py-4 border border-white/10 placeholder-gray-500 text-white rounded-lg focus:outline-none focus:ring-4 focus:ring-blue-500 focus:border-blue-500 text-center text-3xl tracking-widest font-mono"
                required
                autofocus
                disabled={@loading or @rate_limited}
              />
            </div>

            <button
              type="submit"
              disabled={@loading or @rate_limited or @code == ""}
              class="group relative w-full flex justify-center py-3 px-4 border border-transparent text-base font-medium rounded-lg text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
            >
              <%= if @loading do %>
                <.icon name="hero-arrow-path" class="h-5 w-5 mr-2 animate-spin" /> Verifying...
              <% else %>
                <.icon name="hero-lock-closed" class="h-5 w-5 mr-2" /> Verify
              <% end %>
            </button>
          </form>
          
    <!-- Toggle Backup Code -->
          <div class="mt-6 text-center">
            <button
              type="button"
              phx-click="toggle_backup_code"
              class="text-sm font-medium text-blue-600 hover:text-blue-500"
            >
              <%= if @use_backup_code do %>
                <.icon name="hero-device-phone-mobile" class="h-4 w-4 inline" /> Use authenticator app instead
              <% else %>
                <.icon name="hero-key" class="h-4 w-4 inline" /> Use backup code instead
              <% end %>
            </button>
          </div>
        </div>
        
    <!-- Help Text -->
        <div class="text-center text-sm text-gray-600">
          <p>
            Lost your device?
            <.link navigate={~p"/contact"} class="font-medium text-blue-600 hover:text-blue-500">
              Contact support
            </.link>
          </p>
          <p class="mt-2">
            <.link navigate={~p"/login"} class="font-medium text-blue-600 hover:text-blue-500">
              ← Back to login
            </.link>
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp session_expired?(login_time) when is_integer(login_time) do
    current_time = System.system_time(:second)
    current_time - login_time > @verification_timeout_seconds
  end

  defp session_expired?(_), do: true

  defp calculate_time_remaining(login_time) when is_integer(login_time) do
    current_time = System.system_time(:second)
    remaining = @verification_timeout_seconds - (current_time - login_time)
    max(0, remaining)
  end

  defp calculate_time_remaining(_), do: 0

  defp verify_and_process(user, code, use_backup_code) do
    if use_backup_code do
      MFA.verify_backup_code(user, code)
    else
      MFA.verify_code(user, code)
    end
  end

  defp log_audit_event(user, event_type, metadata) do
    Task.start(fn ->
      Audit.log!(user, event_type, user, metadata)
    end)
  end

  defp extract_ip(%{address: {a, b, c, d}}), do: "#{a}.#{b}.#{c}.#{d}"
  defp extract_ip(_), do: "unknown"
end
