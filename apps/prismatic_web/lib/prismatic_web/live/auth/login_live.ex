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
        page_title: "Přihlášení - Prismatic Catch",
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
         |> put_flash(:info, "Úspěšně jste se přihlásili!")}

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
         |> assign(error_message: "Neplatný email nebo heslo")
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
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Login Section -->
      <section class="bg-gray-50 dark:bg-gray-900">
        <div class="flex flex-col items-center justify-center px-6 py-8 mx-auto md:h-screen lg:py-0">
          <!-- Logo -->
          <a
            href="/"
            class="flex items-center mb-6 text-2xl font-semibold text-gray-900 dark:text-white"
          >
            <div class="w-8 h-8 mr-2 bg-blue-600 rounded"></div>
            Prismatic Catch
          </a>
          
    <!-- Login Card -->
          <div class="w-full bg-white rounded-lg shadow dark:border md:mt-0 sm:max-w-md xl:p-0 dark:bg-gray-800 dark:border-gray-700">
            <div class="p-6 space-y-4 md:space-y-6 sm:p-8">
              <h1 class="text-xl font-bold leading-tight tracking-tight text-gray-900 md:text-2xl dark:text-white">
                Přihlášení do účtu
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
                <!-- Error Message -->
                <div
                  :if={@error_message}
                  class="p-4 mb-4 text-sm text-red-800 rounded-lg bg-red-50 dark:bg-gray-800 dark:text-red-400"
                >
                  {@error_message}
                </div>
                
    <!-- Email Field -->
                <div>
                  <label
                    for="email"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Email
                  </label>
                  <input
                    type="email"
                    name="email"
                    id="email"
                    value={@email}
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    placeholder="jan@example.com"
                    required
                  />
                </div>
                
    <!-- Password Field -->
                <div>
                  <label
                    for="password"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Heslo
                  </label>
                  <input
                    type="password"
                    name="password"
                    id="password"
                    value={@password}
                    placeholder="••••••••"
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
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
                        class="w-4 h-4 border border-gray-300 rounded bg-gray-50 focus:ring-3 focus:ring-blue-300 dark:bg-gray-700 dark:border-gray-600 dark:focus:ring-blue-600 dark:ring-offset-gray-800"
                      />
                    </div>
                    <div class="ml-3 text-sm">
                      <label for="remember" class="text-gray-500 dark:text-gray-300">
                        Zapamatovat si
                      </label>
                    </div>
                  </div>
                  <a
                    href="/users/reset_password"
                    class="text-sm font-medium text-blue-600 hover:underline dark:text-blue-500"
                  >
                    Zapomenuté heslo?
                  </a>
                </div>
                
    <!-- Submit Button -->
                <button
                  type="submit"
                  phx-disable-with="Přihlašuji..."
                  class="w-full text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
                >
                  Přihlásit se
                </button>
                
    <!-- Registration Link -->
                <p class="text-sm font-light text-gray-500 dark:text-gray-400">
                  Nemáte ještě účet?
                  <a
                    href="/users/register"
                    class="font-medium text-blue-600 hover:underline dark:text-blue-500"
                  >
                    Registrujte se zde
                  </a>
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
