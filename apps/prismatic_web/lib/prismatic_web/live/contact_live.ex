defmodule PrismaticWeb.ContactLive do
  @moduledoc """
  LiveView for contact form submissions and enterprise inquiries.

  Provides a clean, Flowbite-compliant contact form for collecting user inquiries
  with support for multiple inquiry types (general, enterprise, demo, support, etc.).

  ## Alpine-Mycelial Integration
  - **Telemetry**: 3 events (mount, inquiry_submitted, inquiry_error) for observability
  - **PubSub**: Subscribe/broadcast contact events for cross-module awareness
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Contact
  alias Prismatic.Contact.Inquiry

  @blackboard_topic "prismatic:contact"

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, session, socket) do
    # Alpine-Mycelial: Subscribe to blackboard topic for cross-module coordination
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @blackboard_topic)
    end

    # Alpine-Mycelial: Telemetry event for contact page mount
    :telemetry.execute(
      [:prismatic_web, :contact, :mount],
      %{count: 1},
      %{
        connected: connected?(socket),
        session_id: Map.get(session, "session_id", "anonymous")
      }
    )

    changeset = Contact.change_inquiry(%Inquiry{})

    {:ok,
     socket
     |> assign(:page_title, "Kontakt")
     |> assign(:changeset, changeset)
     |> assign(:check_errors, false)
     |> assign(:submitted, false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate", %{"inquiry" => inquiry_params}, socket) do
    changeset =
      %Inquiry{}
      |> Contact.change_inquiry(inquiry_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, changeset: changeset, check_errors: false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save", %{"inquiry" => inquiry_params}, socket) do
    start_time = System.monotonic_time(:millisecond)

    case Contact.create_inquiry(inquiry_params) do
      {:ok, inquiry} ->
        duration = System.monotonic_time(:millisecond) - start_time

        # Alpine-Mycelial: Telemetry event for successful inquiry submission
        :telemetry.execute(
          [:prismatic_web, :contact, :inquiry_submitted],
          %{count: 1, duration: duration},
          %{
            inquiry_id: inquiry.id,
            inquiry_type: inquiry.inquiry_type,
            email_domain: extract_email_domain(inquiry.email)
          }
        )

        # Alpine-Mycelial: Broadcast inquiry submitted event for cross-module awareness
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          {:inquiry_submitted,
           %{
             inquiry_id: inquiry.id,
             inquiry_type: inquiry.inquiry_type,
             email: inquiry.email,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
           }}
        )

        # Send notification email
        send_inquiry_notification(inquiry)

        {:noreply,
         socket
         |> assign(:submitted, true)
         |> put_flash(:info, "Děkujeme za vaši zprávu! Ozveme se vám co nejdříve.")}

      {:error, %Ecto.Changeset{} = changeset} ->
        duration = System.monotonic_time(:millisecond) - start_time
        error_fields = Enum.map(changeset.errors, fn {field, _} -> field end)

        # Alpine-Mycelial: Telemetry event for inquiry validation errors
        :telemetry.execute(
          [:prismatic_web, :contact, :inquiry_error],
          %{count: 1, duration: duration},
          %{
            error_type: "validation_failed",
            error_fields: error_fields,
            email_domain: extract_email_domain(Ecto.Changeset.get_field(changeset, :email, "unknown"))
          }
        )

        # Alpine-Mycelial: Broadcast inquiry error event (for analytics)
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          @blackboard_topic,
          {:inquiry_failed,
           %{
             reason: :validation_error,
             error_fields: error_fields,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
           }}
        )

        {:noreply, assign(socket, changeset: changeset, check_errors: true)}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    # Convert changeset to form for input_value
    assigns = assign(assigns, :form, to_form(assigns.changeset, as: "inquiry"))

    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Contact Section -->
      <section class="bg-gray-50 dark:bg-gray-900">
        <div class="flex flex-col items-center justify-center px-6 py-8 mx-auto md:min-h-screen lg:py-0">
          <!-- Logo -->
          <a
            href="/"
            class="flex items-center mb-6 text-2xl font-semibold text-gray-900 dark:text-white"
          >
            <div class="w-8 h-8 mr-2 bg-blue-600 rounded"></div>
            Prismatic Catch
          </a>
          
    <!-- Contact Card -->
          <div class="w-full bg-white rounded-lg shadow dark:border md:mt-0 sm:max-w-2xl xl:p-0 dark:bg-gray-800 dark:border-gray-700">
            <div class="p-6 space-y-4 md:space-y-6 sm:p-8">
              <h1 class="text-xl font-bold leading-tight tracking-tight text-gray-900 md:text-2xl dark:text-white">
                Kontaktujte nás
              </h1>

              <div
                :if={@submitted}
                class="p-4 mb-4 text-sm text-green-800 rounded-lg bg-green-50 dark:bg-gray-800 dark:text-green-400"
              >
                <div class="flex items-center">
                  <svg class="flex-shrink-0 w-5 h-5 mr-3" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  <span>Děkujeme za vaši zprávu! Ozveme se vám co nejdříve.</span>
                </div>
              </div>

              <form
                :if={!@submitted}
                id="contact_form"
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
                
    <!-- Two Column Layout -->
                <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <!-- Name Field -->
                  <div>
                    <label
                      for="inquiry_name"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Celé jméno *
                    </label>
                    <input
                      type="text"
                      name="inquiry[name]"
                      id="inquiry_name"
                      value={Phoenix.HTML.Form.input_value(@form, :name)}
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                      placeholder="Jan Novák"
                      required
                    />
                  </div>
                  
    <!-- Email Field -->
                  <div>
                    <label
                      for="inquiry_email"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Email *
                    </label>
                    <input
                      type="email"
                      name="inquiry[email]"
                      id="inquiry_email"
                      value={Phoenix.HTML.Form.input_value(@form, :email)}
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                      placeholder="jan@example.com"
                      required
                    />
                  </div>
                </div>
                
    <!-- Two Column Layout -->
                <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <!-- Company Field -->
                  <div>
                    <label
                      for="inquiry_company"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Společnost
                    </label>
                    <input
                      type="text"
                      name="inquiry[company]"
                      id="inquiry_company"
                      value={Phoenix.HTML.Form.input_value(@form, :company)}
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                      placeholder="Vaše společnost s.r.o."
                    />
                  </div>
                  
    <!-- Phone Field -->
                  <div>
                    <label
                      for="inquiry_phone"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Telefon
                    </label>
                    <input
                      type="tel"
                      name="inquiry[phone]"
                      id="inquiry_phone"
                      value={Phoenix.HTML.Form.input_value(@form, :phone)}
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                      placeholder="+420 123 456 789"
                    />
                  </div>
                </div>
                
    <!-- Inquiry Type -->
                <div>
                  <label
                    for="inquiry_inquiry_type"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Typ dotazu *
                  </label>
                  <select
                    name="inquiry[inquiry_type]"
                    id="inquiry_inquiry_type"
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    required
                  >
                    <option value="">Vyberte typ dotazu</option>
                    <option value="general">Obecný dotaz</option>
                    <option value="enterprise">Enterprise řešení</option>
                    <option value="demo">Požadavek na demo</option>
                    <option value="support">Technická podpora</option>
                    <option value="partnership">Partnerství</option>
                    <option value="technical">Technický dotaz</option>
                    <option value="sales">Prodej</option>
                  </select>
                </div>
                
    <!-- Subject Field -->
                <div>
                  <label
                    for="inquiry_subject"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Předmět *
                  </label>
                  <input
                    type="text"
                    name="inquiry[subject]"
                    id="inquiry_subject"
                    value={Phoenix.HTML.Form.input_value(@form, :subject)}
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    placeholder="Stručný popis vašeho dotazu"
                    required
                  />
                </div>
                
    <!-- Message Field -->
                <div>
                  <label
                    for="inquiry_message"
                    class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                  >
                    Zpráva *
                  </label>
                  <textarea
                    name="inquiry[message]"
                    id="inquiry_message"
                    rows="6"
                    class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                    placeholder="Popište podrobněji váš dotaz nebo požadavek..."
                    required
                  ><%= Phoenix.HTML.Form.input_value(@form, :message) %></textarea>
                </div>
                
    <!-- Submit Button -->
                <button
                  type="submit"
                  phx-disable-with="Odesílám..."
                  class="w-full text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
                >
                  Odeslat zprávu
                </button>
              </form>
              
    <!-- Back to Home Link -->
              <div class="text-sm font-light text-gray-500 dark:text-gray-400 text-center">
                <a href="/" class="font-medium text-blue-600 hover:underline dark:text-blue-500">
                  Zpět na hlavní stránku
                </a>
              </div>
            </div>
          </div>
        </div>
      </section>
    </div>
    """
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

  defp send_inquiry_notification(inquiry) do
    # Send notification to admin
    inquiry
    |> PrismaticWeb.ContactNotifier.new_inquiry_notification()
    |> Prismatic.Mailer.deliver()

    # Send confirmation to submitter
    inquiry
    |> PrismaticWeb.ContactNotifier.inquiry_confirmation()
    |> Prismatic.Mailer.deliver()

    :ok
  end
end
