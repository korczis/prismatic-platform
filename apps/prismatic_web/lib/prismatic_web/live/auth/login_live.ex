defmodule PrismaticWeb.Auth.LoginLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Accounts

  # Redirect if already authenticated
  on_mount {PrismaticWeb.AuthHooks, :redirect_if_authenticated}

  def mount(_params, _session, socket) do
    form = to_form(%{"email" => "", "password" => ""})
    {:ok, assign(socket, form: form)}
  end

  def handle_event("validate", %{"email" => email, "password" => password}, socket) do
    form = to_form(%{"email" => email, "password" => password})
    {:noreply, assign(socket, form: form)}
  end

  def handle_event("login", %{"email" => email, "password" => password}, socket) do
    case Accounts.get_user_by_email_and_password(email, password) do
      {:ok, user} ->
        # Generate proper Phoenix session token
        token = Accounts.generate_user_session_token(user)

        # Store token in LiveView session
        socket = Phoenix.LiveView.put_session(socket, :user_token, token)

        # Navigate to dashboard
        {:noreply, push_navigate(socket, to: "/dashboard")}

      {:error, _reason} ->
        form = to_form(%{"email" => email, "password" => password}, errors: [email: "Invalid email or password"])
        {:noreply, assign(socket, form: form)}
    end
  end

  def render(assigns) do
    ~H"""
    <div class="flex items-center justify-center min-h-screen bg-gray-50">
      <div class="max-w-md w-full space-y-8">
        <div>
          <h2 class="mt-6 text-center text-3xl font-extrabold text-gray-900">
            Sign in to your account
          </h2>
        </div>
        <.form
          for={@form}
          id="login-form"
          phx-submit="login"
          phx-change="validate"
          class="mt-8 space-y-6"
        >
          <div>
            <.input field={@form[:email]} type="email" label="Email" required />
            <.input field={@form[:password]} type="password" label="Password" required />
          </div>
          <div>
            <.button type="submit" class="w-full">Sign in</.button>
          </div>
        </.form>
      </div>
    </div>
    """
  end
end
