defmodule PrismaticWeb.Components.ModalsAndForms do
  @moduledoc """
  Advanced modal dialogs and form components with Flowbite styling.

  This module provides sophisticated modal dialogs and form components following
  Flowbite design patterns with accessibility features and interactive behaviors.

  Key features:
  - Accessible modal dialogs with proper focus management
  - Comprehensive form components with validation
  - Multi-step wizard forms
  - File upload components with drag-and-drop
  - Dynamic form builders
  - Toast notifications and alerts
  - Confirmation dialogs
  - Dark mode support
  """

  use Phoenix.Component
  use Gettext, backend: PrismaticWeb.Gettext

  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  @doc """
  Renders a modal dialog with Flowbite styling.

  This component provides a full-featured modal with backdrop, animations,
  and proper accessibility features.

  ## Examples

      <.modal
        id="user-modal"
        title="Edit User"
        size={:large}
        show={@show_modal}
        on_cancel={JS.patch(~p"/users")}
      >
        <.form for={@form} phx-submit="save">
          <!-- Form content -->
        </.form>
      </.modal>

  ## Attributes

    * `id` (string) - Unique modal identifier
    * `title` (string) - Modal title
    * `size` (string) - Modal size: "small", "medium", "large", "xl" (default: "medium")
    * `show` (boolean) - Whether to show the modal
    * `on_cancel` (JS) - JavaScript to execute when modal is cancelled
    * `footer` (boolean) - Whether to show footer (default: true)
    * `closable` (boolean) - Whether modal can be closed (default: true)
  """
  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :size, :string, default: "medium"
  attr :show, :boolean, default: false
  attr :on_cancel, JS, default: %JS{}
  attr :footer, :boolean, default: true
  attr :closable, :boolean, default: true
  slot :inner_block, required: true
  slot :footer_actions

  @spec modal(term()) :: term()
  def modal(assigns) do
    ~H"""
    <div
      id={@id}
      phx-mounted={@show && show_modal(@id)}
      phx-remove={hide_modal(@id)}
      data-cancel={JS.exec(@on_cancel, "phx-remove")}
      class="relative z-50 hidden"
    >
      <!-- Backdrop -->
      <div
        id={"#{@id}-backdrop"}
        class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity"
        aria-hidden="true"
      />
      
    <!-- Modal container -->
      <div class="fixed inset-0 z-10 overflow-y-auto">
        <div class="flex min-h-full items-end justify-center p-4 text-center sm:items-center sm:p-0">
          <!-- Modal panel -->
          <div
            id={"#{@id}-container"}
            class={[
              "relative transform overflow-hidden rounded-lg bg-white dark:bg-gray-800 text-left shadow-xl transition-all sm:my-8 w-full",
              modal_size_class(@size)
            ]}
            phx-click-away={@closable && JS.exec("data-cancel", to: "##{@id}")}
            phx-window-keydown={@closable && JS.exec("data-cancel", to: "##{@id}")}
            phx-key="escape"
          >
            <!-- Header -->
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <div class="flex items-center justify-between">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                  {@title}
                </h3>
                <%= if @closable do %>
                  <button
                    phx-click={JS.exec("data-cancel", to: "##{@id}")}
                    type="button"
                    class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm p-1.5 ml-auto inline-flex items-center dark:hover:bg-gray-600 dark:hover:text-white transition-colors duration-200"
                  >
                    <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    <span class="sr-only">Close modal</span>
                  </button>
                <% end %>
              </div>
            </div>
            
    <!-- Body -->
            <div class="px-6 py-4">
              {render_slot(@inner_block)}
            </div>
            
    <!-- Footer -->
            <%= if @footer do %>
              <div class="px-6 py-4 bg-gray-50 dark:bg-gray-700 border-t border-gray-200 dark:border-gray-600">
                <div class="flex items-center justify-end space-x-3">
                  <%= if @closable do %>
                    <button
                      phx-click={JS.exec("data-cancel", to: "##{@id}")}
                      type="button"
                      class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 focus:ring-4 focus:ring-gray-200 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:bg-gray-700 dark:hover:text-white dark:focus:ring-gray-700 transition-colors duration-200"
                    >
                      Cancel
                    </button>
                  <% end %>
                  {render_slot(@footer_actions)}
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Renders a confirmation dialog.

  This component provides a simple confirmation dialog for destructive actions.
  """
  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :message, :string, required: true
  attr :confirm_text, :string, default: "Confirm"
  attr :cancel_text, :string, default: "Cancel"
  attr :on_confirm, :any, required: true
  attr :on_cancel, JS, default: %JS{}
  attr :danger, :boolean, default: false

  @spec confirmation_modal(term()) :: term()
  def confirmation_modal(assigns) do
    ~H"""
    <.modal id={@id} title={@title} size="small" on_cancel={@on_cancel}>
      <div class="text-center">
        <div class={[
          "mx-auto flex items-center justify-center h-12 w-12 rounded-full mb-4",
          if @danger do
            "bg-red-100 dark:bg-red-900"
          else
            "bg-blue-100 dark:bg-blue-900"
          end
        ]}>
          <%= if @danger do %>
            <svg
              class="h-6 w-6 text-red-600 dark:text-red-400"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"
              />
            </svg>
          <% else %>
            <svg
              class="h-6 w-6 text-blue-600 dark:text-blue-400"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M8.228 9c.549-1.165 2.03-2 3.772-2 2.21 0 4 1.343 4 3 0 1.4-1.278 2.575-3.006 2.907-.542.104-.994.54-.994 1.093m0 3h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              />
            </svg>
          <% end %>
        </div>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          {@message}
        </p>
      </div>

      <:footer_actions>
        <button
          phx-click={@on_confirm}
          type="button"
          class={[
            "px-4 py-2 text-sm font-medium rounded-lg focus:ring-4 transition-colors duration-200",
            if @danger do
              "text-white bg-red-600 hover:bg-red-700 focus:ring-red-300 dark:bg-red-600 dark:hover:bg-red-700 dark:focus:ring-red-800"
            else
              "text-white bg-blue-600 hover:bg-blue-700 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
            end
          ]}
        >
          {@confirm_text}
        </button>
      </:footer_actions>
    </.modal>
    """
  end

  @doc """
  Renders a dynamic form with Flowbite styling.

  This component provides a flexible form builder with validation and styling.
  """
  attr :for, :any, required: true
  attr :as, :atom, default: nil

  attr :rest, :global, include: ~w(autocomplete name rel action enctype method novalidate target multipart)

  slot :inner_block, required: true

  @spec flowbite_form(term()) :: term()
  def flowbite_form(assigns) do
    ~H"""
    <.form :let={f} for={@for} as={@as} {@rest} class="space-y-6">
      {render_slot(@inner_block, f)}
    </.form>
    """
  end

  @doc """
  Renders a form input field with Flowbite styling.
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :value, :any
  attr :type, :string, default: "text"

  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "the multiple flag for select inputs"
  attr :help, :string, default: nil
  attr :required, :boolean, default: false
  attr :disabled, :boolean, default: false
  attr :readonly, :boolean, default: false
  attr :placeholder, :string, default: nil
  attr :class, :string, default: ""

  attr :rest, :global,
    include:
      ~w(accept autocomplete capture cols disabled form list max maxlength min minlength multiple pattern placeholder readonly required rows size step)

  @spec flowbite_input(term()) :: term()
  def flowbite_input(%{field: %FormField{} = field} = assigns) do
    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(field.errors, &flowbite_translate_error(&1)))
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> flowbite_input()
  end

  @spec flowbite_input(term()) :: term()
  def flowbite_input(%{type: "checkbox"} = assigns) do
    assigns =
      assign_new(assigns, :checked, fn ->
        Phoenix.HTML.Form.normalize_value("checkbox", Map.get(assigns, :value))
      end)

    ~H"""
    <div class={["space-y-2", @class]}>
      <div class="flex items-center">
        <input type="hidden" name={@name} value="false" disabled={@disabled} />
        <input
          type="checkbox"
          id={@id}
          name={@name}
          value="true"
          checked={@checked}
          required={@required}
          disabled={@disabled}
          readonly={@readonly}
          class="w-4 h-4 text-indigo-600 bg-gray-100 border-gray-300 rounded focus:ring-indigo-500 dark:focus:ring-indigo-600 dark:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
          {@rest}
        />
        <%= if @label do %>
          <label for={@id} class="ml-2 text-sm font-medium text-gray-900 dark:text-gray-300">
            {@label}
            <%= if @required do %>
              <span class="text-red-500">*</span>
            <% end %>
          </label>
        <% end %>
      </div>
      <.input_help help={@help} />
      <.input_errors errors={@errors} />
    </div>
    """
  end

  @spec flowbite_input(term()) :: term()
  def flowbite_input(%{type: "select"} = assigns) do
    ~H"""
    <div class={["space-y-2", @class]}>
      <.input_label for={@id} label={@label} required={@required} />
      <select
        id={@id}
        name={@name}
        multiple={@multiple}
        required={@required}
        disabled={@disabled}
        class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
        {@rest}
      >
        <option :if={@prompt} value="">{@prompt}</option>
        {Phoenix.HTML.Form.options_for_select(@options, @value)}
      </select>
      <.input_help help={@help} />
      <.input_errors errors={@errors} />
    </div>
    """
  end

  @spec flowbite_input(term()) :: term()
  def flowbite_input(%{type: "textarea"} = assigns) do
    ~H"""
    <div class={["space-y-2", @class]}>
      <.input_label for={@id} label={@label} required={@required} />
      <textarea
        id={@id}
        name={@name}
        required={@required}
        disabled={@disabled}
        readonly={@readonly}
        placeholder={@placeholder}
        class="block p-2.5 w-full text-sm text-gray-900 bg-gray-50 rounded-lg border border-gray-300 focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
        {@rest}
      ><%= Phoenix.HTML.Form.normalize_value("textarea", @value) %></textarea>
      <.input_help help={@help} />
      <.input_errors errors={@errors} />
    </div>
    """
  end

  @spec flowbite_input(term()) :: term()
  def flowbite_input(%{type: "file"} = assigns) do
    ~H"""
    <div class={["space-y-2", @class]}>
      <.input_label for={@id} label={@label} required={@required} />
      <div class="flex items-center justify-center w-full">
        <label
          for={@id}
          class="flex flex-col items-center justify-center w-full h-64 border-2 border-gray-300 border-dashed rounded-lg cursor-pointer bg-gray-50 dark:hover:bg-bray-800 dark:bg-gray-700 hover:bg-gray-100 dark:border-gray-600 dark:hover:border-gray-500 dark:hover:bg-gray-600 transition-colors duration-200"
        >
          <div class="flex flex-col items-center justify-center pt-5 pb-6">
            <svg class="w-8 h-8 mb-4 text-gray-500 dark:text-gray-400" fill="none" viewBox="0 0 20 16">
              <path
                stroke="currentColor"
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 13h3a3 3 0 0 0 0-6h-.025A5.56 5.56 0 0 0 16 6.5 5.5 5.5 0 0 0 5.207 5.021C5.137 5.017 5.071 5 5 5a4 4 0 0 0 0 8h2.167M10 15V6m0 0L8 8m2-2 2 2"
              />
            </svg>
            <p class="mb-2 text-sm text-gray-500 dark:text-gray-400">
              <span class="font-semibold">Click to upload</span> or drag and drop
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-400">
              SVG, PNG, JPG or GIF (MAX. 800x400px)
            </p>
          </div>
          <input
            id={@id}
            type="file"
            name={@name}
            required={@required}
            disabled={@disabled}
            class="hidden"
            {@rest}
          />
        </label>
      </div>
      <.input_help help={@help} />
      <.input_errors errors={@errors} />
    </div>
    """
  end

  @spec flowbite_input(term()) :: term()
  def flowbite_input(assigns) do
    ~H"""
    <div class={["space-y-2", @class]}>
      <.input_label for={@id} label={@label} required={@required} />
      <input
        type={@type}
        name={@name}
        id={@id}
        value={Phoenix.HTML.Form.normalize_value(@type, @value)}
        required={@required}
        disabled={@disabled}
        readonly={@readonly}
        placeholder={@placeholder}
        class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-indigo-500 dark:focus:border-indigo-500"
        {@rest}
      />
      <.input_help help={@help} />
      <.input_errors errors={@errors} />
    </div>
    """
  end

  @doc """
  Renders a toast notification.
  """
  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :message, :string, required: true
  attr :type, :string, default: "info"
  attr :duration, :integer, default: 5000
  attr :show, :boolean, default: false

  @spec toast(term()) :: term()
  def toast(assigns) do
    ~H"""
    <div
      id={@id}
      phx-mounted={@show && show_toast(@id, @duration)}
      phx-remove={hide_toast(@id)}
      class="fixed top-5 right-5 z-50 hidden"
    >
      <div
        class={[
          "flex items-center w-full max-w-xs p-4 mb-4 text-gray-500 bg-white rounded-lg shadow dark:text-gray-400 dark:bg-gray-800 border-l-4",
          toast_border_color(@type)
        ]}
        role="alert"
      >
        <div class={[
          "inline-flex items-center justify-center flex-shrink-0 w-8 h-8 rounded-lg",
          toast_icon_color(@type)
        ]}>
          <.toast_icon type={@type} />
        </div>
        <div class="ml-3 text-sm font-normal">
          <div class="text-sm font-semibold text-gray-900 dark:text-white">
            {@title}
          </div>
          <div class="text-sm text-gray-500 dark:text-gray-400">
            {@message}
          </div>
        </div>
        <button
          type="button"
          phx-click={hide_toast(@id)}
          class="ml-auto -mx-1.5 -my-1.5 bg-white text-gray-400 hover:text-gray-900 rounded-lg focus:ring-2 focus:ring-gray-300 p-1.5 hover:bg-gray-100 inline-flex h-8 w-8 dark:text-gray-500 dark:hover:text-white dark:bg-gray-800 dark:hover:bg-gray-700"
        >
          <span class="sr-only">Close</span>
          <svg class="w-3 h-3" fill="none" viewBox="0 0 14 14">
            <path
              stroke="currentColor"
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="m1 1 6 6m0 0 6 6M7 7l6-6M7 7l-6 6"
            />
          </svg>
        </button>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp input_label(assigns) do
    ~H"""
    <%= if @label do %>
      <label for={@for} class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
        {@label}
        <%= if @required do %>
          <span class="text-red-500">*</span>
        <% end %>
      </label>
    <% end %>
    """
  end

  defp input_help(assigns) do
    ~H"""
    <%= if @help do %>
      <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
        {@help}
      </p>
    <% end %>
    """
  end

  defp input_errors(assigns) do
    ~H"""
    <%= for error <- @errors do %>
      <p class="mt-2 text-sm text-red-600 dark:text-red-500">
        <svg class="inline w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
          <path
            fill-rule="evenodd"
            d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
            clip-rule="evenodd"
          >
          </path>
        </svg>
        {error}
      </p>
    <% end %>
    """
  end

  defp toast_icon(%{type: "success"} = assigns) do
    ~H"""
    <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
      <path
        fill-rule="evenodd"
        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
        clip-rule="evenodd"
      >
      </path>
    </svg>
    """
  end

  defp toast_icon(%{type: "error"} = assigns) do
    ~H"""
    <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
      <path
        fill-rule="evenodd"
        d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
        clip-rule="evenodd"
      >
      </path>
    </svg>
    """
  end

  defp toast_icon(%{type: "warning"} = assigns) do
    ~H"""
    <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
      <path
        fill-rule="evenodd"
        d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
        clip-rule="evenodd"
      >
      </path>
    </svg>
    """
  end

  defp toast_icon(assigns) do
    ~H"""
    <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
      <path
        fill-rule="evenodd"
        d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
        clip-rule="evenodd"
      >
      </path>
    </svg>
    """
  end

  defp modal_size_class(size) do
    case size do
      "small" -> "sm:max-w-lg"
      "medium" -> "sm:max-w-2xl"
      "large" -> "sm:max-w-4xl"
      "xl" -> "sm:max-w-6xl"
      _ -> "sm:max-w-2xl"
    end
  end

  defp toast_border_color(type) do
    case type do
      "success" -> "border-green-500"
      "error" -> "border-red-500"
      "warning" -> "border-yellow-500"
      _ -> "border-blue-500"
    end
  end

  defp toast_icon_color(type) do
    case type do
      "success" -> "text-green-500 bg-green-100 dark:bg-green-800 dark:text-green-200"
      "error" -> "text-red-500 bg-red-100 dark:bg-red-800 dark:text-red-200"
      "warning" -> "text-yellow-500 bg-yellow-100 dark:bg-yellow-800 dark:text-yellow-200"
      _ -> "text-blue-500 bg-blue-100 dark:bg-blue-800 dark:text-blue-200"
    end
  end

  # JavaScript helper functions
  defp show_modal(js \\ %JS{}, id) do
    js
    |> JS.show(to: "##{id}")
    |> JS.show(
      to: "##{id}-backdrop",
      transition: {"transition-all transform ease-out duration-300", "opacity-0", "opacity-100"}
    )
    |> JS.show(
      to: "##{id}-container",
      transition:
        {"transition-all transform ease-out duration-300", "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
    |> JS.add_class("overflow-hidden", to: "body")
    |> JS.focus_first(to: "##{id}-content")
  end

  defp hide_modal(js \\ %JS{}, id) do
    js
    |> JS.hide(
      to: "##{id}-backdrop",
      transition: {"transition-all transform ease-in duration-200", "opacity-100", "opacity-0"}
    )
    |> JS.hide(
      to: "##{id}-container",
      time: 200,
      transition:
        {"transition-all transform ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
    |> JS.hide(to: "##{id}", transition: {"block", "block", "hidden"})
    |> JS.remove_class("overflow-hidden", to: "body")
    |> JS.pop_focus()
  end

  defp show_toast(js \\ %JS{}, id, duration) do
    js
    |> JS.show(to: "##{id}")
    |> JS.hide(to: "##{id}", delay: duration)
  end

  defp hide_toast(js \\ %JS{}, id) do
    JS.hide(js, to: "##{id}")
  end

  # Error translation (placeholder)
  defp flowbite_translate_error({msg, _opts}), do: msg
  defp flowbite_translate_error(msg), do: msg
end
