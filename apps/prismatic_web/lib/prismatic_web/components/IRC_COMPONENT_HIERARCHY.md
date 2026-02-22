# IRC-Style LLM Interface - Component Hierarchy

## Visual Layout Structure

```
┌──────────────────────────────────────────────────────────────────────┐
│                          HEADER / TOOLBAR                            │
│  ┌────────────────────────────────────────────────────────────────┐ │
│  │  [Claude] [ChatGPT] [Ollama] [LM Studio]   [+ New Chat]       │ │
│  │  <.provider_switcher />                                        │ │
│  └────────────────────────────────────────────────────────────────┘ │
└──────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────┐
│                           MAIN CONTENT AREA                          │
│  ┌──────────────────┬───────────────────────────────────────────┐   │
│  │  LEFT SIDEBAR    │         CENTER CHAT AREA                  │   │
│  │  (320px wide)    │                                           │   │
│  │                  │                                           │   │
│  │ ┌──────────────┐ │  ┌────────────────────────────────────┐  │   │
│  │ │   SEARCH     │ │  │                                    │  │   │
│  │ │ [🔍_______]  │ │  │  ┌──────────────────────────────┐ │  │   │
│  │ └──────────────┘ │  │  │  Hello! How can I help?      │ │  │   │
│  │                  │  │  │  (Assistant message - left)  │ │  │   │
│  │ ┌──────────────┐ │  │  └──────────────────────────────┘ │  │   │
│  │ │  SOCIETIES   │ │  │                                    │  │   │
│  │ │              │ │  │          ┌──────────────────────┐ │  │   │
│  │ │ ☑ Engineering│ │  │          │ I need help with X   │ │  │   │
│  │ │   [5 chs] ✓  │ │  │          │ (User message-right) │ │  │   │
│  │ │              │ │  │          └──────────────────────┘ │  │   │
│  │ │ ○ Data Sci   │ │  │                                    │  │   │
│  │ │   [3 chs]    │ │  │  <.message_stream />               │  │   │
│  │ │              │ │  │                                    │  │   │
│  │ │ ○ Product    │ │  │  [Typing indicator: ●●●]           │  │   │
│  │ │   [4 chs]    │ │  │                                    │  │   │
│  │ └──────────────┘ │  └────────────────────────────────────┘  │   │
│  │ <.society_list/> │                                           │   │
│  │                  │  ┌────────────────────────────────────┐  │   │
│  │ ┌──────────────┐ │  │  [Type your message...________]   │  │   │
│  │ │  CHANNELS    │ │  │                                    │  │   │
│  │ │              │ │  │  Enter to send • Shift+Enter newline│  │   │
│  │ │ # elixir  [3]│ │  │  [Send ✈]                          │  │   │
│  │ │ # phoenix    │ │  │  <.input_bar />                    │  │   │
│  │ │ # liveview[7]│ │  └────────────────────────────────────┘  │   │
│  │ │ # database   │ │                                           │   │
│  │ └──────────────┘ │                                           │   │
│  │ <.channel_list/> │                                           │   │
│  └──────────────────┴───────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────────────┘
```

## Component Tree

```
LiveView Root
├── Header
│   └── .provider_switcher
│       ├── [Claude Button]
│       ├── [ChatGPT Button]
│       ├── [Ollama Button]
│       └── [LM Studio Button]
│
├── Main Container
│   ├── Left Sidebar (320px)
│   │   ├── .society_list
│   │   │   ├── Search Input
│   │   │   ├── Society Item 1
│   │   │   │   ├── Name + Badge
│   │   │   │   ├── Description
│   │   │   │   └── Checkmark (if active)
│   │   │   ├── Society Item 2
│   │   │   └── Society Item 3
│   │   │
│   │   └── .channel_list
│   │       ├── Channel Item 1 (# + name + unread badge)
│   │       ├── Channel Item 2
│   │       └── Channel Item 3
│   │
│   └── Center Chat Area (flex-1)
│       ├── .message_stream (scrollable)
│       │   ├── History Loader (if loading)
│       │   ├── .message_item (role: :assistant)
│       │   │   ├── Avatar (left)
│       │   │   ├── Message Bubble
│       │   │   └── Timestamp + Copy Button
│       │   ├── .message_item (role: :user)
│       │   │   ├── Message Bubble
│       │   │   ├── Avatar (right)
│       │   │   └── Timestamp + Copy Button
│       │   └── Typing Indicator (if typing)
│       │       └── [●●● animated dots]
│       │
│       └── .input_bar (fixed bottom)
│           ├── Textarea (phx-hook="AutoResize")
│           ├── Character Counter
│           ├── Keyboard Shortcuts Hint
│           └── Send Button
│
└── Empty States (conditional)
    └── .empty_state
        ├── Icon (large circular background)
        ├── Title
        ├── Description
        ├── CTA Button
        └── Recent Topics (optional)
```

## Component Dependencies

```
llm_irc_components.ex
├── Phoenix.Component (use)
├── PrismaticWeb.CoreComponents (import)
│   └── .icon component
└── Phoenix.LiveView.JS (alias)

hooks.js
├── AutoResize Hook
│   └── textarea auto-resize logic
├── MessageStream Hook
│   ├── MutationObserver (auto-scroll)
│   └── scroll event listener (history loading)
└── Copy-to-Clipboard Event
    ├── navigator.clipboard (modern)
    └── execCommand fallback (legacy)

llm_irc_demo_live.ex
├── PrismaticWeb LiveView (use)
├── LlmIrcComponents (import)
├── Mock Data Functions
│   ├── mock_societies/0
│   ├── mock_channels/1
│   └── mock_messages/1
└── Event Handlers
    ├── select_provider
    ├── select_society
    ├── select_channel
    ├── send_message
    └── search_societies
```

## Data Flow

### Provider Selection
```
User clicks [ChatGPT button]
  ↓
phx-click={JS.push("select_provider")}
  ↓
handle_event("select_provider", %{"provider" => "chatgpt"}, socket)
  ↓
assign(socket, :current_provider, :chatgpt)
  ↓
Re-render with new provider styling
```

### Message Sending
```
User types message + presses Enter
  ↓
phx-submit={JS.push("send_message")}
  ↓
handle_event("send_message", %{"message" => content}, socket)
  ↓
1. Add user message to messages list
2. Set streaming: true
3. Process.send_after(self(), :start_typing, 500)
4. Process.send_after(self(), {:add_assistant_message, content}, 2000)
  ↓
handle_info(:start_typing, socket)
  ↓
assign(socket, :typing, true)
  ↓
[Typing indicator appears]
  ↓
handle_info({:add_assistant_message, content}, socket)
  ↓
1. Add assistant message to messages list
2. Set typing: false, streaming: false
  ↓
MessageStream hook auto-scrolls to bottom
```

### Auto-Scroll Behavior
```
New message added to DOM
  ↓
MutationObserver detects childList change
  ↓
scrollToBottom() callback triggered
  ↓
requestAnimationFrame(() => {
  el.scrollTop = el.scrollHeight;
})
  ↓
Smooth scroll to newest message
```

### History Loading
```
User scrolls to top
  ↓
scroll event listener detects scrollTop < 100
  ↓
pushEvent('load_history', {})
  ↓
handle_event("load_history", _params, socket)
  ↓
assign(socket, :loading_history, true)
  ↓
[Spinner appears at top]
  ↓
Load more messages (from DB/API)
  ↓
Prepend to messages list
  ↓
assign(socket, :loading_history, false)
```

## Responsive Breakpoints

### Mobile (< 640px)
```
┌─────────────────────┐
│  [=] Provider Menu  │
│  [+ New Chat]       │
├─────────────────────┤
│  [Collapsed Sidebar]│
│  (Slide-over menu)  │
│                     │
│  ┌───────────────┐  │
│  │  Messages     │  │
│  │  (full width) │  │
│  │               │  │
│  └───────────────┘  │
│  ┌───────────────┐  │
│  │ [Input Bar]   │  │
│  └───────────────┘  │
└─────────────────────┘
```

### Tablet (640px - 1024px)
```
┌─────────────────────────────────┐
│ [≡] Provider Pills [+ New Chat] │
├───────┬─────────────────────────┤
│ Side  │  Messages               │
│ (280) │  (flex-1)               │
│       │                         │
│       │  ┌──────────────────┐   │
│ [Nav] │  │  Chat Area       │   │
│       │  │                  │   │
│       │  └──────────────────┘   │
│       │  [Input Bar]            │
└───────┴─────────────────────────┘
```

### Desktop (> 1024px)
```
┌────────────────────────────────────────────────────┐
│ Provider Pills              [+ New Chat] [Settings]│
├──────────┬───────────────────────────────┬─────────┤
│ Sidebar  │  Main Chat Area               │ Right   │
│ (320px)  │  (flex-1)                     │ Panel   │
│          │                               │ (opt.)  │
│ Search   │  ┌────────────────────────┐   │         │
│          │  │                        │   │ Memory  │
│ Societies│  │  Messages              │   │ Search  │
│          │  │                        │   │ Tools   │
│ Channels │  │                        │   │         │
│          │  └────────────────────────┘   │         │
│          │  [Input Bar with shortcuts]   │         │
└──────────┴───────────────────────────────┴─────────┘
```

## State Management

### LiveView Assigns
```elixir
socket.assigns = %{
  # Provider State
  current_provider: :claude,           # Current LLM provider
  available_providers: [...],          # List of available providers

  # Navigation State
  societies: [...],                    # All societies
  current_society: %{id, name, ...},   # Selected society
  channels: [...],                     # Channels in current society
  current_channel: %{id, name, ...},   # Selected channel
  search_query: "",                    # Society search filter

  # Message State
  messages: [%{id, role, content, ...}], # Message history
  input_value: "",                     # Current input text
  streaming: false,                    # LLM response in progress
  typing: false,                       # Show typing indicator

  # UI State
  loading_societies: false,            # Society list loading
  loading_history: false,              # Message history loading
  show_left_panel: true,               # Sidebar visibility
  show_right_panel: false              # Right panel visibility
}
```

### Component Props
```elixir
# Provider Switcher
@current_provider (atom)
@providers (list)
@on_change (JS)

# Society List
@societies (list of maps)
@current_society (map)
@loading (boolean)
@search_query (string)
@on_select (JS)
@on_search (JS)

# Channel List
@channels (list of maps)
@current_channel (map)
@on_select (JS)

# Message Item
@role (:user | :assistant | :system)
@content (string)
@timestamp (DateTime)
@avatar_url (string | nil)

# Input Bar
@value (string)
@disabled (boolean)
@on_submit (JS)
@on_change (JS)
@max_length (integer)

# Message Stream
@messages (list of maps)
@typing (boolean)
@loading_history (boolean)
@on_load_history (JS)

# Empty State
@title (string)
@description (string)
@cta_label (string)
@cta_action (JS)
@icon (string)
@recent_topics (list)
```

## Icon Mapping

```elixir
# Provider Icons
:claude     → "hero-sparkles"
:chatgpt    → "hero-chat-bubble-left-right"
:ollama     → "hero-server"
:lm_studio  → "hero-computer-desktop"

# Role Icons (avatars)
:user       → "hero-user"
:assistant  → "hero-sparkles"
:system     → "hero-cpu-chip"

# UI Icons
Channel prefix       → "hero-hashtag"
Search input        → "hero-magnifying-glass"
New chat button     → "hero-plus"
Copy button         → "hero-clipboard"
Empty state         → "hero-chat-bubble-left-right"
Checkmark (active)  → "hero-check-circle"
Loading (send)      → "hero-arrow-path" (with animate-spin)
Send button         → "hero-paper-airplane"
```

## CSS Class Patterns

### Spacing
```css
/* Container padding */
p-4   → 1rem (16px)
p-6   → 1.5rem (24px)

/* Element gaps */
gap-2 → 0.5rem (8px)
gap-4 → 1rem (16px)
gap-6 → 1.5rem (24px)

/* Vertical spacing */
space-y-2 → margin-top: 0.5rem
space-y-4 → margin-top: 1rem
```

### Borders & Shadows
```css
/* Borders */
border-gray-200 dark:border-gray-700
rounded-lg     → border-radius: 0.5rem
rounded-full   → border-radius: 9999px

/* Shadows */
shadow-sm  → subtle shadow
shadow-lg  → prominent shadow
```

### Transitions
```css
transition-all duration-200
hover:bg-gray-100 dark:hover:bg-gray-700
focus:ring-2 focus:ring-offset-2 focus:ring-blue-500
```

### Layout
```css
/* Flexbox */
flex flex-col          → column layout
flex items-center      → vertical center
flex justify-between   → space between

/* Sizing */
w-80   → width: 20rem (320px)
h-full → height: 100%
flex-1 → flex-grow: 1

/* Overflow */
overflow-hidden
overflow-y-auto
```

---

**Reference**: See `LLM_IRC_COMPONENTS.md` for detailed API documentation
**Demo**: Run `mix phx.server` and visit `/llm-irc-demo`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
