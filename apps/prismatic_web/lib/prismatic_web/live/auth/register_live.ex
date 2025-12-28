defmodule PrismaticWeb.Auth.RegisterLive do
  @moduledoc """
  LiveView for user registration with email verification.

  Provides a Flowbite-compliant registration form with real-time validation,
  password strength checking, and email verification flow.

  ## Alpine-Mycelial Integration
  - **Telemetry**: 3 events (mount, success, error) for observability
  - **PubSub**: Subscribe/broadcast registration events for cross-module awareness
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Accounts
  alias Prismatic.Accounts.User

  @blackboard_topic "prismatic:auth:register"

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, session, socket) do
    # Alpine-Mycelial: Subscribe to blackboard topic for cross-module coordination
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @blackboard_topic)
    end

    # Alpine-Mycelial: Telemetry event for registration page mount
    :telemetry.execute(
      [:prismatic_web, :auth, :register_mount],
      %{count: 1},
      %{
        connected: connected?(socket),
        session_id: Map.get(session, "session_id", "anonymous")
      }
    )

    changeset = Accounts.change_user_registration(%User{})

    socket = assign(socket, page_title: "Registrace - Prismatic Catch", changeset: changeset, check_errors: false)

    {:ok, socket, temporary_assigns: [changeset: nil]}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save", %{"user" => user_params}, socket) do
    start_time = System.monotonic_time(:millisecond)

    case Accounts.register_user(user_params) do
      {:ok, user} ->
        {:ok, _} =
          Accounts.deliver_user_confirmation_instructions(
            user,
            &url(~p"/users/confirm/#{&1}")
          )

        duration = System.monotonic_time(:millisecond) - start_time

        # Alpine-Mycelial: Telemetry event for successful registration
        :telemetry.execute(
          [:prismatic_web, :auth, :registration_success],
          %{count: 1, duration: duration},
          %{
            user_id: user.id,
            email_domain: extract_email_domain(user.email)
          }
        )

        # Alpine-Mycelial: Broadcast registration event for cross-module awareness
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          {:user_registered, %{user_id: user.id, email: user.email, name: user.name}}
        )

        changeset = Accounts.change_user_registration(user)

        {:noreply,
         socket
         |> assign(changeset: changeset)
         |> put_flash(:info, "Registrace byla úspěšná! Zkontrolujte svůj email pro potvrzení.")
         |> redirect(to: ~p"/")}

      {:error, %Ecto.Changeset{} = changeset} ->
        duration = System.monotonic_time(:millisecond) - start_time
        error_fields = changeset.errors |> Keyword.keys() |> Enum.map(&to_string/1)

        # Alpine-Mycelial: Telemetry event for registration error
        :telemetry.execute(
          [:prismatic_web, :auth, :registration_error],
          %{count: 1, duration: duration},
          %{
            error_type: "validation_failed",
            error_fields: error_fields
          }
        )

        {:noreply, assign(socket, check_errors: true, changeset: changeset)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate", %{"user" => user_params}, socket) do
    changeset =
      %User{}
      |> Accounts.change_user_registration(user_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, changeset: changeset, check_errors: false)}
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
    # Convert changeset to form for input_value
    assigns = assign(assigns, :form, to_form(assigns.changeset, as: "user"))

    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Registration Section -->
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
          
    <!-- Registration Card -->
          <div class="w-full bg-white rounded-lg shadow dark:border md:mt-0 sm:max-w-md xl:p-0 dark:bg-gray-800 dark:border-gray-700">
            <div class="p-6 space-y-4 md:space-y-6 sm:p-8">
              <h1 class="text-xl font-bold leading-tight tracking-tight text-gray-900 md:text-2xl dark:text-white">
                Vytvořit účet
              </h1>

              <form
                id="registration_form"
                phx-submit="save"
                phx-change="validate"
                class="space-y-4 md:space-y-6"
              >
                <!-- Error Messages -->
                <div
                  :if={@check_errors and @changeset.errors != []}
                  class="p-4 mb-4 text-sm text-red-800 rounded-lg bg-red-50 dark:bg-gray-800 dark:text-red-400"
                >
                  Opravte prosím chyby níže.
                </div>
                
    <!-- Name Field -->
                <div>
                  <label
                    for="user_name"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Celé jméno
                  </label>
                  <input
                    type="text"
                    name="user[name]"
                    id="user_name"
                    value={Phoenix.HTML.Form.input_value(@form, :name)}
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    placeholder="Jan Novák"
                    required
                  />
                </div>
                
    <!-- Email Field -->
                <div>
                  <label
                    for="user_email"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Email
                  </label>
                  <input
                    type="email"
                    name="user[email]"
                    id="user_email"
                    value={Phoenix.HTML.Form.input_value(@form, :email)}
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    placeholder="jan@example.com"
                    required
                  />
                </div>
                
    <!-- Password Field -->
                <div>
                  <label
                    for="user_password"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Heslo
                  </label>
                  <input
                    type="password"
                    name="user[password]"
                    id="user_password"
                    value={Phoenix.HTML.Form.input_value(@form, :password)}
                    placeholder="••••••••"
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    required
                  />
                </div>
                
    <!-- Password Requirements -->
                <div class="text-sm text-gray-500 dark:text-gray-400">
                  <p class="mb-1">Heslo musí obsahovat:</p>
                  <ul class="list-disc list-inside space-y-1">
                    <li>Alespoň 8 znaků</li>
                    <li>Jedno velké písmeno</li>
                    <li>Jedno malé písmeno</li>
                    <li>Jednu číslici nebo speciální znak</li>
                  </ul>
                </div>
                
    <!-- Terms Acceptance -->
                <div class="flex items-start">
                  <div class="flex items-center h-5">
                    <input
                      id="user_terms_accepted"
                      name="user[terms_accepted]"
                      aria-describedby="terms"
                      type="checkbox"
                      value="true"
                      checked={Phoenix.HTML.Form.input_value(@form, :terms_accepted)}
                      class="w-4 h-4 border border-gray-300 rounded bg-gray-50 focus:ring-3 focus:ring-blue-300 dark:bg-gray-700 dark:border-gray-600 dark:focus:ring-blue-600 dark:ring-offset-gray-800"
                      required
                    />
                  </div>
                  <div class="ml-3 text-sm">
                    <label for="user_terms_accepted" class="font-light text-gray-500 dark:text-gray-300">
                      Souhlasím s
                      <a
                        class="font-medium text-blue-600 hover:underline dark:text-blue-500"
                        href="/terms"
                      >
                        Podmínkami používání
                      </a>
                      a
                      <a
                        class="font-medium text-blue-600 hover:underline dark:text-blue-500"
                        href="/privacy"
                      >
                        Zásadami ochrany osobních údajů
                      </a>
                    </label>
                  </div>
                </div>
                
    <!-- Terms Error Display -->
                <div
                  :if={@check_errors and Keyword.get(@changeset.errors, :terms_accepted)}
                  class="text-sm text-red-600 dark:text-red-400"
                >
                  {elem(Keyword.get(@changeset.errors, :terms_accepted, {"", []}), 0)}
                </div>
                
    <!-- Submit Button -->
                <button
                  type="submit"
                  phx-disable-with="Vytvářím účet..."
                  class="w-full text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
                >
                  Vytvořit účet
                </button>
              </form>
              
    <!-- Login Link -->
              <p class="text-sm font-light text-gray-500 dark:text-gray-400">
                Již máte účet?
                <a
                  href="/users/log_in"
                  class="font-medium text-blue-600 hover:underline dark:text-blue-500"
                >
                  Přihlásit se zde
                </a>
              </p>
            </div>
          </div>
        </div>
      </section>
    </div>
    """
  end
end
