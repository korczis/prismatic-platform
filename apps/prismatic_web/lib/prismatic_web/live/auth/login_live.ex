defmodule PrismaticWeb.Auth.LoginLive do
  @moduledoc """
  LiveView for user login with email and password authentication.

  Provides a clean, Flowbite-compliant login form with real-time validation
  and secure authentication using the Accounts context.

  ## Alpine-Mycelial Integration
  - **Telemetry**: 3 events (mount, success, failure) for observability
  - **PubSub**: Subscribe/broadcast login events for cross-module awareness
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Accounts

  @blackboard_topic "prismatic:auth:login"

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, session, socket) do
    # Alpine-Mycelial: Subscribe to blackboard topic for cross-module coordination
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @blackboard_topic)
    end

    # Alpine-Mycelial: Telemetry event for login page mount
    :telemetry.execute(
      [:prismatic_web, :auth, :login_mount],
      %{count: 1},
      %{
        connected: connected?(socket),
        session_id: Map.get(session, "session_id", "anonymous")
      }
    )

    socket =
      assign(socket,
        page_title: "Login - HAWKEYE Visitor Intelligence",
        email: "",
        password: "",
        error_message: nil,
        trigger_submit: false
      )

    {:ok, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("validate", %{"email" => email, "password" => password}, socket) do
    socket =
      socket
      |> assign(email: email, password: password)
      |> assign(error_message: nil, trigger_submit: false)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("login", %{"email" => email, "password" => password}, socket) do
    start_time = System.monotonic_time(:millisecond)

    case Accounts.authenticate_user(email, password) do
      {:ok, user} ->
        duration = System.monotonic_time(:millisecond) - start_time

        # Alpine-Mycelial: Telemetry event for successful login
        :telemetry.execute(
          [:prismatic_web, :auth, :login_success],
          %{count: 1, duration: duration},
          %{
            user_id: user.id,
            email_domain: extract_email_domain(email)
          }
        )

        # Alpine-Mycelial: Broadcast login success event for cross-module awareness
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          {:user_logged_in,
           %{user_id: user.id, email: email, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}}
        )

        # Set credentials in socket and trigger form submission to controller
        {:noreply,
         socket
         |> assign(email: email, password: password, trigger_submit: true)
         |> put_flash(:info, "Successfully logged in!")}

      {:error, :invalid_credentials} ->
        duration = System.monotonic_time(:millisecond) - start_time

        # Alpine-Mycelial: Telemetry event for failed login
        :telemetry.execute(
          [:prismatic_web, :auth, :login_failure],
          %{count: 1, duration: duration},
          %{
            email_domain: extract_email_domain(email),
            error_type: "invalid_credentials"
          }
        )

        # Alpine-Mycelial: Broadcast login failure event (for security monitoring)
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          {:login_failed,
           %{email: email, timestamp: DateTime.truncate(DateTime.utc_now(), :second), reason: :invalid_credentials}}
        )

        {:noreply,
         socket
         |> assign(error_message: "Invalid email or password")
         |> assign(password: "", trigger_submit: false)}
    end
  end

  # Alpine-Mycelial: Helper function to extract email domain for telemetry metadata
  defp extract_email_domain(email) when is_binary(email) do
    email
    |> String.split("@")
    |> List.last()
    |> case do
      nil -> "unknown"
      domain -> domain
    end
  end

  defp extract_email_domain(_), do: "unknown"

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Login Section -->
      <section class="bg-gray-950">
        <div class="flex flex-col items-center justify-center px-6 py-8 mx-auto md:h-screen lg:py-0">
          <!-- Logo -->
          <a
            href="/"
            class="flex items-center mb-6 text-2xl font-semibold text-white"
          >
            <span class="text-3xl mr-2">🦅</span> HAWKEYE
          </a>
          
    <!-- Login Card -->
          <div class="w-full bg-white/[0.03] rounded-lg shadow border md:mt-0 sm:max-w-md xl:p-0 bg-white/[0.03] border-white/5">
            <div class="p-6 space-y-4 md:space-y-6 sm:p-8">
              <h1 class="text-xl font-bold leading-tight tracking-tight text-white md:text-2xl text-white">
                Sign in to your account
              </h1>

              <form
                id="login_form"
                phx-submit="login"
                phx-change="validate"
                action={~p"/users/log_in"}
                method="post"
                phx-trigger-action={@trigger_submit}
                class="space-y-4 md:space-y-6"
              >
                <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
                <!-- Error Message -->
                <div
                  :if={@error_message}
                  class="p-4 mb-4 text-sm text-red-800 rounded-lg bg-red-50 bg-white/[0.03] text-red-400"
                >
                  {@error_message}
                </div>
                
    <!-- Email Field -->
                <div>
                  <label
                    for="email"
                    class="block mb-2 text-sm font-medium text-white"
                  >
                    Email
                  </label>
                  <input
                    type="email"
                    name="email"
                    id="email"
                    value={@email}
                    class="bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 bg-white/5 border-white/5 placeholder-gray-500 text-white focus:ring-blue-500 focus:border-blue-500"
                    placeholder="jan@example.com"
                    required
                  />
                </div>
                
    <!-- Password Field -->
                <div>
                  <label
                    for="password"
                    class="block mb-2 text-sm font-medium text-white"
                  >
                    Password
                  </label>
                  <input
                    type="password"
                    name="password"
                    id="password"
                    value={@password}
                    placeholder="••••••••"
                    class="bg-white/[0.03] border border-white/10 text-white text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 bg-white/5 border-white/5 placeholder-gray-500 text-white focus:ring-blue-500 focus:border-blue-500"
                    required
                  />
                </div>
                
    <!-- Remember Me & Forgot Password -->
                <div class="flex items-center justify-between">
                  <div class="flex items-start">
                    <div class="flex items-center h-5">
                      <input
                        id="remember"
                        aria-describedby="remember"
                        type="checkbox"
                        class="w-4 h-4 border border-white/10 rounded bg-gray-50 focus:ring-3 focus:ring-blue-500/50 bg-white/5 border-white/5 focus:ring-blue-500/30 ring-offset-gray-950"
                      />
                    </div>
                    <div class="ml-3 text-sm">
                      <label for="remember" class="text-gray-400">
                        Remember me
                      </label>
                    </div>
                  </div>
                  <span
                    class="text-sm font-medium text-gray-500 cursor-not-allowed"
                    title="Password reset is not yet available"
                  >
                    Forgot password?
                  </span>
                </div>
                
    <!-- Submit Button -->
                <button
                  type="submit"
                  phx-disable-with="Signing in..."
                  class="w-full text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:outline-none focus:ring-blue-500/50 font-medium rounded-lg text-sm px-5 py-2.5 text-center bg-blue-600 hover:bg-blue-700 focus:ring-blue-500/30"
                >
                  Sign in
                </button>
                
    <!-- Demo Account Info -->
                <p class="text-sm font-light text-gray-400 text-center">
                  Demo: <code class="text-blue-600">demo@hawkeye.app</code> / <code class="text-blue-600">demo123456</code>
                </p>
              </form>
            </div>
          </div>
        </div>
      </section>
    </div>
    """
  end
end
