defmodule PrismaticWeb.Auth.MfaSetupLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Accounts.Audit
  alias PrismaticWeb.Accounts.MFA
  alias PrismaticWeb.Accounts.User

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if is_nil(user) do
      {
        :ok,
        redirect(socket, to: "/login")
        # |> put_flash(:error, "You must be logged in to access this page.")
      }
    else
      {:ok,
       socket
       |> assign(:user, user)
       |> assign(:step, get_initial_step(user))
       |> assign(:secret, nil)
       |> assign(:qr_code, nil)
       |> assign(:backup_codes, nil)
       |> assign(:verification_code, "")
       |> assign(:error, nil)
       |> assign(:loading, false)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_setup", _params, socket) do
    secret = MFA.generate_secret()

    case MFA.generate_qr_code(secret, socket.assigns.user.email) do
      {:ok, qr_code} ->
        {:noreply,
         socket
         |> assign(:step, :show_qr)
         |> assign(:secret, secret)
         |> assign(:qr_code, qr_code)
         |> assign(:error, nil)}

      {:error, reason} ->
        {:noreply, assign(socket, :error, "Failed to generate QR code: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("verify_code", %{"code" => code}, socket) do
    user = socket.assigns.user
    secret = socket.assigns.secret

    {:noreply, assign(socket, :loading, true)}

    case MFA.enable_mfa(user, secret, code) do
      {:ok, updated_user} ->
        # Log audit event
        Audit.log!(user, "mfa_enabled", updated_user, %{method: "totp"})

        backup_codes = updated_user.mfa_backup_codes

        {:noreply,
         socket
         |> assign(:user, updated_user)
         |> assign(:backup_codes, backup_codes)
         |> assign(:step, :show_backup_codes)
         |> assign(:error, nil)
         |> assign(:loading, false)
         |> put_flash(:success, "Multi-Factor Authentication has been enabled successfully!")}

      {:error, :invalid_code} ->
        {:noreply,
         socket
         |> assign(:error, "Invalid verification code. Please try again.")
         |> assign(:loading, false)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:error, "Failed to enable MFA: #{inspect(reason)}")
         |> assign(:loading, false)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("disable_mfa", _params, socket) do
    user = socket.assigns.user

    case MFA.disable_mfa(user) do
      {:ok, updated_user} ->
        # Log audit event
        Audit.log!(user, "mfa_disabled", updated_user, %{})

        {:noreply,
         socket
         |> assign(:user, updated_user)
         |> assign(:step, :disabled)
         |> assign(:secret, nil)
         |> assign(:qr_code, nil)
         |> assign(:backup_codes, nil)
         |> put_flash(:info, "Multi-Factor Authentication has been disabled.")}

      {:error, reason} ->
        {:noreply, assign(socket, :error, "Failed to disable MFA: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("regenerate_backup_codes", _params, socket) do
    user = socket.assigns.user

    case MFA.regenerate_backup_codes(user) do
      {:ok, updated_user, new_codes} ->
        # Log audit event
        Audit.log!(user, "mfa_backup_codes_regenerated", updated_user, %{
          codes_count: length(new_codes)
        })

        {:noreply,
         socket
         |> assign(:user, updated_user)
         |> assign(:backup_codes, new_codes)
         |> put_flash(:success, "Backup codes have been regenerated.")}

      {:error, reason} ->
        {:noreply, assign(socket, :error, "Failed to regenerate backup codes: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("download_backup_codes", _params, socket) do
    codes = socket.assigns.backup_codes

    if codes do
      content = format_backup_codes_for_download(codes, socket.assigns.user.email)

      {:noreply, push_event(socket, "download", %{filename: "prismatic-backup-codes.txt", content: content})}
    else
      {:noreply, socket}
    end
  end

  defp get_initial_step(%User{mfa_enabled: true}), do: :enabled
  defp get_initial_step(%User{mfa_enabled: false}), do: :disabled

  defp format_backup_codes_for_download(codes, email) do
    """
    Prismatic Platform - Multi-Factor Authentication Backup Codes
    ==============================================================

    Account: #{email}
    Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()}

    IMPORTANT: Store these backup codes in a secure location.
    Each code can only be used once.

    Backup Codes:
    #{Enum.map_join(MFA.format_backup_codes(codes), "\n", &"  - #{&1}")}

    ==============================================================
    """
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_user={@current_user}>
      <div class="min-h-screen bg-gray-50 py-12 px-4 sm:px-6 lg:px-8">
        <div class="max-w-3xl mx-auto">
          <div class="bg-white shadow-lg rounded-lg overflow-hidden">
            <!-- Header -->
            <div class="bg-gradient-to-r from-blue-600 to-blue-700 px-6 py-8">
              <h1 class="text-3xl font-bold text-white">Multi-Factor Authentication</h1>
              <p class="mt-2 text-blue-100">
                Add an extra layer of security to your account
              </p>
            </div>
            
    <!-- Content -->
            <div class="px-6 py-8">
              <%= if @error do %>
                <div class="mb-6 bg-red-50 border-l-4 border-red-400 p-4">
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

              <%= case @step do %>
                <% :disabled -> %>
                  {render_disabled_state(assigns)}
                <% :show_qr -> %>
                  {render_qr_step(assigns)}
                <% :show_backup_codes -> %>
                  {render_backup_codes_step(assigns)}
                <% :enabled -> %>
                  {render_enabled_state(assigns)}
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp render_disabled_state(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-blue-50 border-l-4 border-blue-400 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <.icon name="hero-information-circle" class="h-5 w-5 text-blue-400" />
          </div>
          <div class="ml-3">
            <p class="text-sm text-blue-700">
              Multi-Factor Authentication (MFA) is currently <strong>disabled</strong> for your account.
            </p>
          </div>
        </div>
      </div>

      <div class="prose max-w-none">
        <h3 class="text-lg font-medium text-gray-900">What is MFA?</h3>
        <p class="text-gray-600">
          Multi-Factor Authentication adds an extra layer of security by requiring a verification
          code from your mobile device in addition to your password when signing in.
        </p>

        <h3 class="text-lg font-medium text-gray-900 mt-6">How it works</h3>
        <ol class="text-gray-600 space-y-2">
          <li>
            Install an authenticator app on your mobile device (Google Authenticator, Authy, etc.)
          </li>
          <li>Scan the QR code we provide to link your account</li>
          <li>Enter the 6-digit code from your app to verify the setup</li>
          <li>Save your backup codes in a secure location</li>
        </ol>
      </div>

      <div class="flex justify-end pt-6 border-t">
        <button
          phx-click="start_setup"
          class="inline-flex items-center px-6 py-3 border border-transparent text-base font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          <.icon name="hero-shield-check" class="h-5 w-5 mr-2" /> Enable MFA
        </button>
      </div>
    </div>
    """
  end

  defp render_qr_step(assigns) do
    ~H"""
    <div class="space-y-6">
      <div>
        <h3 class="text-lg font-medium text-gray-900 mb-4">Step 1: Scan QR Code</h3>
        <p class="text-gray-600 mb-6">
          Scan this QR code with your authenticator app:
        </p>

        <div class="flex justify-center bg-white p-8 border-2 border-gray-200 rounded-lg">
          {Phoenix.HTML.raw(@qr_code)}
        </div>
      </div>

      <div>
        <h3 class="text-lg font-medium text-gray-900 mb-2">Or enter this code manually:</h3>
        <div class="bg-gray-50 p-4 rounded-lg border border-gray-200">
          <code class="text-lg font-mono text-gray-900 tracking-wider">{@secret}</code>
        </div>
      </div>

      <div>
        <h3 class="text-lg font-medium text-gray-900 mb-4">Step 2: Verify Setup</h3>
        <p class="text-gray-600 mb-4">
          Enter the 6-digit code from your authenticator app to verify:
        </p>

        <form phx-submit="verify_code">
          <div class="flex gap-4">
            <input
              type="text"
              name="code"
              inputmode="numeric"
              pattern="[0-9]{6}"
              maxlength="6"
              placeholder="000000"
              class="flex-1 text-center text-2xl tracking-widest font-mono rounded-lg border-gray-300 focus:border-blue-500 focus:ring-blue-500"
              required
              autofocus
            />
            <button
              type="submit"
              disabled={@loading}
              class="inline-flex items-center px-6 py-3 border border-transparent text-base font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              <%= if @loading do %>
                <.icon name="hero-arrow-path" class="h-5 w-5 mr-2 animate-spin" /> Verifying...
              <% else %>
                Verify & Enable
              <% end %>
            </button>
          </div>
        </form>
      </div>
    </div>
    """
  end

  defp render_backup_codes_step(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-yellow-50 border-l-4 border-yellow-400 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <.icon name="hero-exclamation-triangle" class="h-5 w-5 text-yellow-400" />
          </div>
          <div class="ml-3">
            <p class="text-sm text-yellow-700 font-medium">
              Save these backup codes in a secure location!
            </p>
            <p class="text-sm text-yellow-700 mt-1">
              You can use these codes to access your account if you lose your device.
              Each code can only be used once.
            </p>
          </div>
        </div>
      </div>

      <div>
        <h3 class="text-lg font-medium text-gray-900 mb-4">Your Backup Codes</h3>
        <div class="bg-gray-50 p-6 rounded-lg border-2 border-gray-200">
          <div class="grid grid-cols-2 gap-4 font-mono text-lg">
            <%= for code <- MFA.format_backup_codes(@backup_codes) do %>
              <div class="bg-white px-4 py-3 rounded border border-gray-300 text-center">
                {code}
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <div class="flex gap-4 pt-6 border-t">
        <button
          phx-click="download_backup_codes"
          class="flex-1 inline-flex justify-center items-center px-6 py-3 border border-gray-300 text-base font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          <.icon name="hero-arrow-down-tray" class="h-5 w-5 mr-2" /> Download Codes
        </button>
        <.link
          navigate="/dashboard"
          class="flex-1 inline-flex justify-center items-center px-6 py-3 border border-transparent text-base font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          Continue to Dashboard
        </.link>
      </div>
    </div>
    """
  end

  defp render_enabled_state(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-green-50 border-l-4 border-green-400 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <.icon name="hero-check-circle" class="h-5 w-5 text-green-400" />
          </div>
          <div class="ml-3">
            <p class="text-sm text-green-700 font-medium">
              Multi-Factor Authentication is <strong>enabled</strong> for your account.
            </p>
          </div>
        </div>
      </div>

      <div class="bg-gray-50 p-6 rounded-lg">
        <dl class="space-y-4">
          <div>
            <dt class="text-sm font-medium text-gray-500">Status</dt>
            <dd class="mt-1 text-sm text-gray-900">Active</dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">Enabled On</dt>
            <dd class="mt-1 text-sm text-gray-900">
              {Calendar.strftime(@user.mfa_enabled_at, "%B %d, %Y at %I:%M %p")}
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">Backup Codes</dt>
            <dd class="mt-1 text-sm text-gray-900">
              {length(@user.mfa_backup_codes)} remaining
            </dd>
          </div>
        </dl>
      </div>

      <div class="flex gap-4 pt-6 border-t">
        <button
          phx-click="regenerate_backup_codes"
          class="flex-1 inline-flex justify-center items-center px-6 py-3 border border-gray-300 text-base font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
        >
          <.icon name="hero-arrow-path" class="h-5 w-5 mr-2" /> Regenerate Backup Codes
        </button>
        <button
          phx-click="disable_mfa"
          data-confirm="Are you sure you want to disable Multi-Factor Authentication? This will make your account less secure."
          class="flex-1 inline-flex justify-center items-center px-6 py-3 border border-red-300 text-base font-medium rounded-md text-red-700 bg-white hover:bg-red-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
        >
          <.icon name="hero-shield-exclamation" class="h-5 w-5 mr-2" /> Disable MFA
        </button>
      </div>
    </div>
    """
  end
end
