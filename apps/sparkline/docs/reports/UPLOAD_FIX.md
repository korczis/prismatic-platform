# Phoenix LiveView Image Upload Fix

## Root Cause
The `live_file_input` component is hidden (`class="hidden"`) which prevents the browser's file input change event from properly triggering the upload flow. While the input is inside a label (which should make it clickable), the hidden class may be interfering with the event propagation.

## Fix (Minimal Patch)

Replace the upload section in `lib/sparkline_web/live/app/home_live.ex` at line 646-657:

```elixir
# REPLACE THIS (lines 646-657):
<%= if length(@uploads.image.entries) == 0 do %>
  <svg class="mx-auto h-12 w-12 text-base-content opacity-50" fill="none" stroke="currentColor" viewBox="0 0 24 24">
    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M15 13l-3-3m0 0l-3 3m3-3v12"></path>
  </svg>
  <p class="mt-2">
    <label class="btn btn-primary btn-sm">
      Choose Image
      <.live_file_input upload={@uploads.image} class="hidden" />
    </label>
  </p>
<% end %>

# WITH THIS:
<%= if length(@uploads.image.entries) == 0 do %>
  <svg class="mx-auto h-12 w-12 text-base-content opacity-50" fill="none" stroke="currentColor" viewBox="0 0 24 24">
    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M15 13l-3-3m0 0l-3 3m3-3v12"></path>
  </svg>
  <p class="mt-2">
    <label for="upload-image" class="btn btn-primary btn-sm cursor-pointer">
      Choose Image
    </label>
    <.live_file_input upload={@uploads.image} id="upload-image" class="sr-only" />
  </p>

  <!-- DEV ONLY: Image URL Fallback -->
  <%= if Application.get_env(:sparkline, :env) == :dev do %>
    <div class="divider">OR (Dev Only)</div>
    <input type="text"
           name="image_url"
           placeholder="Enter image URL (dev only)"
           class="input input-bordered input-sm w-full"
           phx-blur="set_image_url" />
  <% end %>
<% end %>
```

## Additional Dev-Only URL Handler

Add this handler to `home_live.ex` after line 61:

```elixir
@impl true
def handle_event("set_image_url", %{"value" => url}, socket) when url != "" do
  # Dev-only: Set image URL for testing
  if Application.get_env(:sparkline, :env) == :dev do
    socket = assign(socket, :dev_image_url, url)
    {:noreply, socket}
  else
    {:noreply, socket}
  end
end

def handle_event("set_image_url", _, socket), do: {:noreply, socket}
```

## Key Changes

1. **Removed `hidden` class**: Changed to `sr-only` (screen-reader only) which keeps the input functional but visually hidden
2. **Added explicit `id`**: Links the label to the input explicitly using `for` and `id` attributes
3. **Added `cursor-pointer`**: Makes it clear the label is clickable
4. **Added dev-only URL fallback**: Allows testing with image URLs during development

## Testing

1. Click "Choose Image" button - file dialog should open
2. Select an image file
3. Watch server logs for `[UPLOAD PROGRESS]` messages
4. In dev mode, alternatively enter an image URL in the fallback field

## Why This Works

The `hidden` class sets `display: none` which can prevent events from firing properly. Using `sr-only` instead keeps the element in the DOM flow but visually hidden, allowing proper event handling while maintaining the visual design.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
