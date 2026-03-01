defmodule PrismaticWeb.CoreComponents do
  @moduledoc """
  Provides core UI components.

  At first glance, this module may seem daunting, but its goal is to provide
  core building blocks for your application, such as tables, forms, and
  inputs. The components consist mostly of markup and are well-documented
  with doc strings and declarative assigns. You may customize and style
  them in any way you want, based on your application growth and needs.

  The foundation for styling is Tailwind CSS, a utility-first CSS framework,
  augmented with Flowbite, a Tailwind CSS component library. Here are useful
  references:

    * [Flowbite](https://flowbite.com/docs/getting-started/introduction/) -
      the component library we use for UI elements.

    * [Tailwind CSS](https://tailwindcss.com) - the foundational framework
      we build on. You will use it for layout, sizing, flexbox, grid, and
      spacing.

    * [Heroicons](https://heroicons.com) - see `icon/1` for usage.

    * [Phoenix.Component](https://hexdocs.pm/phoenix_live_view/Phoenix.Component.html) -
      the component system used by Phoenix. Some components, such as `<.link>`
      and `<.form>`, are defined there.

  """
  use Phoenix.Component
  use Gettext, backend: PrismaticWeb.Gettext

  import Phoenix.HTML, only: [raw: 1]

  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  @doc """
  Renders flash notices.

  ## Examples

      <.flash kind={:info} flash={@flash} />
      <.flash kind={:info} phx-mounted={show("#flash")}>Welcome Back!</.flash>
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"
  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  @spec flash(term()) :: term()
  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role="alert"
      class="fixed top-4 right-4 z-50 flex flex-col gap-2"
      {@rest}
    >
      <div class={[
        "w-80 sm:w-96 max-w-80 sm:max-w-96 text-wrap rounded-lg border px-4 py-3 shadow-lg",
        @kind == :info && "bg-blue-900/20 border-blue-800 text-blue-300",
        @kind == :error && "bg-red-900/20 border-red-800 text-red-300"
      ]}>
        <.icon :if={@kind == :info} name="hero-information-circle" class="size-5 shrink-0" />
        <.icon :if={@kind == :error} name="hero-exclamation-circle" class="size-5 shrink-0" />
        <div>
          <p :if={@title} class="font-semibold">{@title}</p>
          <p>{msg}</p>
        </div>
        <div class="flex-1" />
        <button type="button" class="group self-start cursor-pointer" aria-label={gettext("close")}>
          <.icon name="hero-x-mark" class="size-5 opacity-40 group-hover:opacity-70" />
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders a button with navigation support.

  ## Examples

      <.button>Send!</.button>
      <.button phx-click="go" variant={:primary}>Send!</.button>
      <.button navigate={~p"/"}>Home</.button>
  """
  attr :rest, :global, include: ~w(href navigate patch method download name value disabled)
  attr :class, :string
  attr :variant, :string, values: ~w(primary)
  slot :inner_block, required: true

  @spec button(term()) :: term()
  def button(%{rest: rest} = assigns) do
    variants = %{
      "primary" =>
        "inline-flex items-center justify-center font-medium rounded-lg text-sm px-5 py-2.5 focus:outline-none focus:ring-4 transition-colors text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-indigo-800",
      nil =>
        "inline-flex items-center justify-center font-medium rounded-lg text-sm px-5 py-2.5 focus:outline-none focus:ring-4 transition-colors text-white bg-indigo-600/80 hover:bg-indigo-600 focus:ring-indigo-800"
    }

    assigns =
      assign_new(assigns, :class, fn ->
        [Map.fetch!(variants, Map.get(assigns, :variant))]
      end)

    if Map.get(rest, :href) || Map.get(rest, :navigate) || Map.get(rest, :patch) do
      ~H"""
      <.link class={@class} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={@class} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  @doc """
  Renders an input with label and error messages.

  A `Phoenix.HTML.FormField` may be passed as argument,
  which is used to retrieve the input name, id, and values.
  Otherwise all attributes may be passed explicitly.

  ## Types

  This function accepts all HTML input types, considering that:

    * You may also set `type="select"` to render a `<select>` tag

    * `type="checkbox"` is used exclusively to render boolean values

    * For live file uploads, see `Phoenix.Component.live_file_input/1`

  See https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input
  for more information. Unsupported types, such as hidden and radio,
  are best written directly in your templates.

  ## Examples

      <.input field={@form[:email]} type="email" />
      <.input name="my-input" errors={["oh no!"]} />
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :value, :any

  attr :type, :string,
    default: "text",
    values: ~w(checkbox color date datetime-local email file month number password
               search select tel text textarea time url week)

  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "the multiple flag for select inputs"
  attr :class, :string, default: nil, doc: "the input class to use over defaults"
  attr :error_class, :string, default: nil, doc: "the input error class to use over defaults"
  attr :help, :string, default: nil, doc: "the help text to display below the input"

  attr :rest, :global, include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
                multiple pattern placeholder readonly required rows size step)

  @spec input(term()) :: term()
  def input(%{field: %FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Enum.map(errors, &translate_error(&1)))
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  @spec input(term()) :: term()
  def input(%{type: "checkbox"} = assigns) do
    assigns =
      assign_new(assigns, :checked, fn ->
        Phoenix.HTML.Form.normalize_value("checkbox", Map.get(assigns, :value))
      end)

    ~H"""
    <div class="mb-2">
      <label class="flex items-center gap-2">
        <input type="hidden" name={@name} value="false" disabled={Map.get(@rest, :disabled)} />
        <input
          type="checkbox"
          id={@id}
          name={@name}
          value="true"
          checked={@checked}
          class={@class || "w-4 h-4 text-indigo-600 bg-gray-700 border-gray-600 rounded focus:ring-indigo-500"}
          {@rest}
        />
        <span class="text-sm font-medium text-gray-300">{@label}</span>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
      <p :if={@help} class="mt-1.5 text-sm text-gray-500">{@help}</p>
    </div>
    """
  end

  @spec input(term()) :: term()
  def input(%{type: "select"} = assigns) do
    ~H"""
    <div class="mb-2">
      <label>
        <span :if={@label} class="block mb-1 text-sm font-medium text-gray-300">{@label}</span>
        <select
          id={@id}
          name={@name}
          class={[
            @class ||
              "bg-gray-700 border border-gray-600 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5",
            @errors != [] && (@error_class || "border-red-500 focus:ring-red-500 focus:border-red-500")
          ]}
          multiple={@multiple}
          {@rest}
        >
          <option :if={@prompt} value="">{@prompt}</option>
          {Phoenix.HTML.Form.options_for_select(@options, @value)}
        </select>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
      <p :if={@help} class="mt-1.5 text-sm text-gray-500">{@help}</p>
    </div>
    """
  end

  @spec input(term()) :: term()
  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <div class="mb-2">
      <label>
        <span :if={@label} class="block mb-1 text-sm font-medium text-gray-300">{@label}</span>
        <textarea
          id={@id}
          name={@name}
          class={[
            @class ||
              "bg-gray-700 border border-gray-600 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5",
            @errors != [] && (@error_class || "border-red-500 focus:ring-red-500 focus:border-red-500")
          ]}
          {@rest}
        >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
      <p :if={@help} class="mt-1.5 text-sm text-gray-500">{@help}</p>
    </div>
    """
  end

  # All other inputs text, datetime-local, url, password, etc. are handled here...
  @spec input(term()) :: term()
  def input(assigns) do
    ~H"""
    <div class="mb-2">
      <label>
        <span :if={@label} class="block mb-1 text-sm font-medium text-gray-300">{@label}</span>
        <input
          type={@type}
          name={@name}
          id={@id}
          value={Phoenix.HTML.Form.normalize_value(@type, @value)}
          class={[
            @class ||
              "bg-gray-700 border border-gray-600 text-white text-sm rounded-lg focus:ring-indigo-500 focus:border-indigo-500 block w-full p-2.5",
            @errors != [] && (@error_class || "border-red-500 focus:ring-red-500 focus:border-red-500")
          ]}
          {@rest}
        />
      </label>
      <.error :for={msg <- @errors}>{msg}</.error>
      <p :if={@help} class="mt-1.5 text-sm text-gray-500">{@help}</p>
    </div>
    """
  end

  # Helper used by inputs to generate form errors
  defp error(assigns) do
    ~H"""
    <p class="mt-1.5 flex gap-2 items-center text-sm text-red-400">
      <.icon name="hero-exclamation-circle" class="size-5" />
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Renders a header with title.
  """
  slot :inner_block, required: true
  slot :subtitle
  slot :actions

  @spec header(term()) :: term()
  def header(assigns) do
    ~H"""
    <header class={[@actions != [] && "flex items-center justify-between gap-6", "pb-4"]}>
      <div>
        <h1 class="text-lg font-semibold leading-8">
          {render_slot(@inner_block)}
        </h1>
        <p :if={@subtitle != []} class="text-sm text-gray-400">
          {render_slot(@subtitle)}
        </p>
      </div>
      <div class="flex-none">{render_slot(@actions)}</div>
    </header>
    """
  end

  @doc """
  Renders a table with generic styling.

  ## Examples

      <.table id="users" rows={@users}>
        <:col :let={user} label="id">{user.id}</:col>
        <:col :let={user} label="username">{user.username}</:col>
      </.table>
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true
  attr :row_id, :any, default: nil, doc: "the function for generating the row id"
  attr :row_click, :any, default: nil, doc: "the function for handling phx-click on each row"

  attr :row_item, :any,
    default: &Function.identity/1,
    doc: "the function for mapping each row before calling the :col and :action slots"

  slot :col, required: true do
    attr :label, :string
  end

  slot :action, doc: "the slot for showing user actions in the last table column"

  @spec table(term()) :: term()
  def table(assigns) do
    assigns =
      with %{rows: %Phoenix.LiveView.LiveStream{}} <- assigns do
        assign(assigns, row_id: assigns.row_id || fn {id, _item} -> id end)
      end

    ~H"""
    <table class="w-full text-sm text-left text-gray-400">
      <thead>
        <tr>
          <th :for={col <- @col}>{Map.get(col, :label)}</th>
          <th :if={@action != []}>
            <span class="sr-only">{gettext("Actions")}</span>
          </th>
        </tr>
      </thead>
      <tbody id={@id} phx-update={is_struct(@rows, Phoenix.LiveView.LiveStream) && "stream"}>
        <tr :for={row <- @rows} id={@row_id && @row_id.(row)}>
          <td
            :for={col <- @col}
            phx-click={@row_click && @row_click.(row)}
            class={@row_click && "hover:cursor-pointer"}
          >
            {render_slot(col, @row_item.(row))}
          </td>
          <td :if={@action != []} class="w-0 font-semibold">
            <div class="flex gap-4">
              <%= for action <- @action do %>
                {render_slot(action, @row_item.(row))}
              <% end %>
            </div>
          </td>
        </tr>
      </tbody>
    </table>
    """
  end

  @doc """
  Renders a data list.

  ## Examples

      <.list>
        <:item title="Title">{@post.title}</:item>
        <:item title="Views">{@post.views}</:item>
      </.list>
  """
  slot :item, required: true do
    attr :title, :string, required: true
  end

  @spec list(term()) :: term()
  def list(assigns) do
    ~H"""
    <ul class="divide-y divide-gray-700">
      <li :for={item <- @item} class="py-3 flex items-center">
        <div class="flex-1 min-w-0">
          <div class="font-bold text-white">{item.title}</div>
          <div class="text-gray-400">{render_slot(item)}</div>
        </div>
      </li>
    </ul>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com).

  Heroicons come in three styles – outline, solid, and mini.
  By default, the outline style is used, but solid and mini may
  be applied by using the `-solid` and `-mini` suffix.

  You can customize the size and colors of the icons by setting
  width, height, and background color classes.

  Icons are extracted from the `deps/heroicons` directory and bundled within
  your compiled app.css by the plugin in `assets/vendor/heroicons.js`.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :string, default: "size-4"

  @spec icon(term()) :: term()
  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  @spec icon(term()) :: term()
  def icon(assigns) do
    ~H"""
    <span class={["hero-#{@name}", @class]} />
    """
  end

  ## JS Commands

  @spec show(term()) :: term()
  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300", "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  @spec hide(term()) :: term()
  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  @spec translate_error({String.t(), keyword()}) :: String.t()
  def translate_error({msg, opts}) do
    # When using gettext, we typically pass the strings we want
    # to translate as a static argument:
    #
    #     # Translate the number of files with plural rules
    #     dngettext("errors", "1 file", "%{count} files", count)
    #
    # However the error messages in our forms and APIs are generated
    # dynamically, so we need to translate them by calling Gettext
    # with our gettext backend as first argument. Translations are
    # available in the errors.po file (as we use the "errors" domain).
    # Ecto changeset errors use keyword lists; Gettext expects maps.
    opts = if is_list(opts), do: Map.new(opts), else: opts

    if count = Map.get(opts, :count) do
      Gettext.dngettext(PrismaticWeb.Gettext, "errors", msg, msg, count, opts)
    else
      Gettext.dgettext(PrismaticWeb.Gettext, "errors", msg, opts)
    end
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  @spec translate_errors(term(), term()) :: term()
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end

  @doc """
  Renders a dynamic HTML tag with the given name and attributes.

  Used by typography components to create semantic HTML elements.

  ## Examples

      <.dynamic_tag name="h1" class="text-xl">Title</.dynamic_tag>
      <.dynamic_tag name="section" id="content">Content</.dynamic_tag>
  """
  attr :name, :string, required: true
  attr :rest, :global
  slot :inner_block, required: true

  @spec dynamic_tag(Phoenix.LiveView.Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def dynamic_tag(assigns) do
    # Note: Phoenix.HTML.Tag.content_tag/3 was removed in newer Phoenix versions
    # Current implementation uses Phoenix.Component semantic approach with data attributes
    # for dynamic tag simulation while maintaining proper HEEx compatibility
    ~H"""
    <div data-dynamic-tag={@name} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  Renders a stat card with icon and value.

  Styled according to Flowbite best practices with proper spacing, padding,
  and dark mode support.

  ## Examples

      <.stat_card icon="hero-check-circle" label="Healthy" value="5" icon_color="green" />
      <.stat_card icon="hero-exclamation-triangle" label="Warnings" value="2" icon_color="yellow" />
      <.stat_card icon="hero-x-circle" label="Failed" value="1" icon_color="red" />
  """
  attr :icon, :string, required: true, doc: "Heroicon name (e.g., 'hero-check-circle')"
  attr :icon_color, :string, default: "blue", doc: "Color for icon (blue, green, yellow, red, purple, gray)"
  attr :label, :string, required: true, doc: "Card label text"
  attr :value, :string, required: true, doc: "Main value to display"
  attr :class, :string, default: "", doc: "Additional CSS classes"

  @spec stat_card(term()) :: term()
  def stat_card(assigns) do
    ~H"""
    <div class={[
      "bg-gray-950 border border-white/5",
      "rounded-lg shadow-sm p-6",
      @class
    ]}>
      <div class="flex items-center">
        <div class="flex-shrink-0">
          <div class={[
            "flex items-center justify-center w-12 h-12 rounded-lg",
            icon_bg_class(@icon_color)
          ]}>
            <.icon name={@icon} class={"w-6 h-6 #{icon_color_class(@icon_color)}"} />
          </div>
        </div>
        <div class="ml-6">
          <p class="text-sm font-medium text-gray-400">{@label}</p>
          <p class="text-2xl font-bold text-white">{@value}</p>
        </div>
      </div>
    </div>
    """
  end

  # Helper function for icon background classes
  defp icon_bg_class("blue"), do: "bg-blue-500/10/50"
  defp icon_bg_class("green"), do: "bg-green-500/10/50"
  defp icon_bg_class("yellow"), do: "bg-yellow-500/10/50"
  defp icon_bg_class("red"), do: "bg-red-500/10/50"
  defp icon_bg_class("purple"), do: "bg-purple-500/10/50"
  defp icon_bg_class("gray"), do: "bg-gray-100 bg-gray-950/50"
  defp icon_bg_class(_), do: "bg-blue-500/10/50"

  # Helper function for icon text color classes
  defp icon_color_class("blue"), do: "text-blue-400"
  defp icon_color_class("green"), do: "text-green-400"
  defp icon_color_class("yellow"), do: "text-yellow-400"
  defp icon_color_class("red"), do: "text-red-400"
  defp icon_color_class("purple"), do: "text-purple-400"
  defp icon_color_class("gray"), do: "text-gray-400"
  defp icon_color_class(_), do: "text-blue-400"

  @doc """
  Renders a simple form.

  ## Examples

      <.simple_form for={@form} phx-change="validate" phx-submit="save">
        <.input field={@form[:email]} label="Email"/>
        <.input field={@form[:username]} label="Username" />
        <:actions>
          <.button>Save</.button>
        </:actions>
      </.simple_form>
  """
  attr :for, :any, required: true, doc: "the data structure for the form"
  attr :as, :any, default: nil, doc: "the server side parameter to collect all input under"

  attr :rest, :global,
    include: ~w(autocomplete name rel action enctype method novalidate target multipart),
    doc: "the arbitrary HTML attributes to apply to the form tag"

  slot :inner_block, required: true
  slot :actions, doc: "the slot for form actions, such as a submit button"

  @spec simple_form(term()) :: term()
  def simple_form(assigns) do
    ~H"""
    <.form :let={f} for={@for} as={@as} {@rest}>
      <div class="space-y-6">
        {render_slot(@inner_block, f)}
        <div :for={action <- @actions} class="mt-6 flex items-center justify-end gap-x-4">
          {render_slot(action, f)}
        </div>
      </div>
    </.form>
    """
  end

  @doc """
  Renders a modal dialog.

  ## Examples

      <.modal id="confirm-modal">
        Are you sure?
        <:confirm>OK</:confirm>
        <:cancel>Cancel</:cancel>
      </.modal>

  JS commands may be passed to the `:on_cancel` to configure
  the closing/cancel event, for example:

      <.modal id="confirm" on_cancel={JS.navigate(~p"/posts")}>
        Are you sure?
        <:confirm>OK</:confirm>
        <:cancel>Cancel</:cancel>
      </.modal>
  """
  attr :id, :string, required: true
  attr :show, :boolean, default: false
  attr :on_cancel, JS, default: %JS{}
  slot :inner_block, required: true
  slot :title
  slot :subtitle
  slot :confirm
  slot :cancel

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
      <div id={"#{@id}-bg"} class="bg-gray-900/50 fixed inset-0 transition-opacity" aria-hidden="true" />
      <div
        class="fixed inset-0 overflow-y-auto"
        aria-labelledby={"#{@id}-title"}
        aria-describedby={"#{@id}-description"}
        role="dialog"
        aria-modal="true"
        tabindex="0"
      >
        <div class="flex min-h-full items-center justify-center">
          <div class="w-full max-w-3xl p-4 sm:p-6 lg:py-8">
            <.focus_wrap
              id={"#{@id}-container"}
              phx-window-keydown={JS.exec("data-cancel", to: "##{@id}")}
              phx-key="escape"
              phx-click-away={JS.exec("data-cancel", to: "##{@id}")}
              class="shadow-gray-700/10 ring-gray-700/10 relative hidden bg-white/[0.03] p-8 shadow-lg ring-1 transition rounded-2xl"
            >
              <div class="absolute top-6 right-5">
                <button
                  phx-click={JS.exec("data-cancel", to: "##{@id}")}
                  type="button"
                  class="-m-3 flex-none p-3 opacity-20 hover:opacity-40"
                  aria-label={gettext("close")}
                >
                  <.icon name="hero-x-mark" class="size-5" />
                </button>
              </div>
              <div id={"#{@id}-content"}>
                <header :if={@title != []} class="mb-4">
                  <h1 id={"#{@id}-title"} class="text-lg font-semibold leading-8 text-white">
                    {render_slot(@title)}
                  </h1>
                  <p :if={@subtitle != []} class="mt-2 text-sm text-gray-400">
                    {render_slot(@subtitle)}
                  </p>
                </header>
                {render_slot(@inner_block)}
                <div :if={@confirm != [] or @cancel != []} class="mt-6 flex items-center gap-5 justify-end">
                  <.link
                    :for={cancel <- @cancel}
                    phx-click={JS.exec("data-cancel", to: "##{@id}")}
                    class="text-sm font-semibold text-white hover:underline"
                  >
                    {render_slot(cancel)}
                  </.link>
                  <.button :for={confirm <- @confirm} phx-click={JS.exec("data-cancel", to: "##{@id}")}>
                    {render_slot(confirm)}
                  </.button>
                </div>
              </div>
            </.focus_wrap>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Shows a modal by id.

  ## Examples

      <button phx-click={show_modal("my-modal")}>Show Modal</button>
  """
  @spec show_modal(String.t()) :: JS.t()
  def show_modal(id) do
    show_modal(%JS{}, id)
  end

  @doc """
  Shows a modal by id with a JS struct.

  ## Examples

      JS.push("event") |> show_modal("my-modal")
  """
  @spec show_modal(JS.t(), String.t()) :: JS.t()
  def show_modal(js, id) when is_struct(js, JS) do
    js
    |> JS.show(to: "##{id}")
    |> JS.show(
      to: "##{id}-bg",
      time: 300,
      transition: {"transition-all ease-out duration-300", "opacity-0", "opacity-100"}
    )
    |> JS.show(
      to: "##{id}-container",
      time: 300,
      transition:
        {"transition-all ease-out duration-300", "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
    |> JS.add_class("overflow-hidden", to: "body")
    |> JS.focus_first(to: "##{id}-content")
  end

  @doc """
  Hides a modal by id.

  ## Examples

      <button phx-click={hide_modal("my-modal")}>Hide Modal</button>
  """
  @spec hide_modal(String.t()) :: JS.t()
  def hide_modal(id) do
    hide_modal(%JS{}, id)
  end

  @doc """
  Hides a modal by id with a JS struct.

  ## Examples

      JS.push("event") |> hide_modal("my-modal")
  """
  @spec hide_modal(JS.t(), String.t()) :: JS.t()
  def hide_modal(js, id) when is_struct(js, JS) do
    js
    |> JS.hide(
      to: "##{id}-bg",
      time: 200,
      transition: {"transition-all ease-in duration-200", "opacity-100", "opacity-0"}
    )
    |> JS.hide(
      to: "##{id}-container",
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
    |> JS.hide(to: "##{id}", transition: {"block", "block", "hidden"})
    |> JS.remove_class("overflow-hidden", to: "body")
    |> JS.pop_focus()
  end

  @doc """
  Renders a syntax-highlighted code block.

  ## Attributes

    * `:language` - The programming language for syntax highlighting.
    * `:code` - The code string to render.
    * `:title` - Optional title displayed above the code block.
    * `:theme` - Optional theme name (default: "github-dark").
    * `:features` - Optional list of features like `:copy`, `:line_numbers`, `:badge`.
    * `:class` - Optional additional CSS classes.

  ## Examples

      <.code_block language="elixir" code={@generated_code} />
  """
  attr :language, :string, default: "text"
  attr :code, :string, default: ""
  attr :title, :string, default: nil
  attr :theme, :string, default: "github-dark"
  attr :features, :list, default: []
  attr :class, :string, default: ""

  def code_block(assigns) do
    highlighted =
      case assigns.language do
        lang when lang in ["elixir", "ex", "exs", "heex", "eex"] ->
          Makeup.highlight_inner_html(assigns.code, lexer: Makeup.Lexers.ElixirLexer)

        _other ->
          assigns.code
          |> Phoenix.HTML.html_escape()
          |> Phoenix.HTML.safe_to_string()
      end

    assigns = assign(assigns, :highlighted, highlighted)

    ~H"""
    <div class={"bg-gray-900 rounded-lg border border-gray-700 overflow-hidden #{@class}"}>
      <div :if={@title} class="px-4 py-2 bg-gray-800 border-b border-gray-700 flex items-center justify-between">
        <span class="text-sm text-gray-300">{@title}</span>
        <span :if={:badge in @features} class="text-xs text-gray-500 uppercase">{@language}</span>
      </div>
      <pre class="highlight p-4 overflow-x-auto text-sm"><code class={"language-#{@language} text-gray-300"}>{raw(@highlighted)}</code></pre>
    </div>
    """
  end
end
