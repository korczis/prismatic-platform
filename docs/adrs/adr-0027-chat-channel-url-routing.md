# ADR-0027: Chat Channel URL Routing

**Date**: 2025-01-28  
**Status**: Accepted  
**Deciders**: Tidewave  

## Context

The chat system needs URL-based navigation to specific channels to support:
- Direct linking to channels (e.g., `/chat/debug` for `#debug`)
- Browser back/forward navigation
- Bookmarking specific channels
- Deep linking from other parts of the application

Currently, channel switching happens only through UI interactions without URL updates.

## Problem

Without URL routing for channels:
- Users cannot bookmark or share specific channels
- Browser navigation (back/forward) doesn't work as expected
- No direct entry point to specific channels
- Poor UX for multi-tab chat usage

## Decision

Implement channel-based URL routing with these patterns:

### URL Structure
- **Base chat**: `/chat` → defaults to `#general`
- **Specific channel**: `/chat/{channel}` → maps to `#{channel}`
- **Examples**:
  - `/chat/debug` → `#debug` channel
  - `/chat/agents` → `#agents` channel  
  - `/chat/system` → `#system` channel

### Implementation Requirements

1. **URL Normalization**:
   - Channel names in URLs are without `#` prefix
   - Case-insensitive routing (`/chat/DEBUG` → `#debug`)
   - Sanitized for URL safety (spaces → hyphens, etc.)

2. **Navigation Behavior**:
   - Channel switching updates browser URL via `patch`
   - Direct URL access loads correct channel and messages
   - Invalid channels redirect to `#general` with warning

3. **Backward Compatibility**:
   - Existing `/chat` route continues to work (defaults to `#general`)
   - UI channel switching maintains current UX

## Implementation

### Router Changes
```elixir
# In router.ex
live "/chat", ChatLive, :index
live "/chat/:channel", ChatLive, :show
```

### LiveView Updates
```elixir
# Handle URL parameters
def handle_params(%{"channel" => channel}, _uri, socket) do
  channel_name = normalize_channel_name(channel)
  # Load channel messages and update state
end

# Update URL when switching channels
def handle_event("switch_channel", %{"channel" => channel}, socket) do
  channel_path = String.replace(channel, "#", "")
  {:noreply, push_patch(socket, to: ~p"/chat/#{channel_path}")}
end
```

### Channel Name Normalization
- Remove `#` prefix for URLs  
- Convert to lowercase
- Replace spaces with hyphens
- Validate against allowed channel list

## Testing Requirements

### Unit Tests
- URL parameter parsing and normalization
- Channel switching updates URL correctly
- Invalid channel handling

### Integration Tests  
- Direct navigation to `/chat/debug` loads `#debug`
- Channel switching updates browser URL
- Browser back/forward navigation works
- Invalid channels redirect appropriately

### E2E Tests
- User can bookmark and return to specific channel
- Shared URLs open correct channel for other users
- URL updates when switching channels via UI

## Consequences

**Positive:**
- Improved UX with proper browser navigation
- Bookmarkable and shareable channel links
- Better integration with browser history
- SEO-friendly URLs for public channels

**Negative:**
- Additional URL handling complexity
- Need to maintain URL-channel mapping
- Potential for URL/UI state inconsistencies
- Migration considerations for existing bookmarks

## Examples

```bash
# Direct channel access
GET /chat/debug     → #debug channel
GET /chat/agents    → #agents channel  
GET /chat/system    → #system channel

# Invalid channels
GET /chat/invalid   → redirect to /chat (with warning)
GET /chat/          → #general channel (default)
```

## Validation

- [ ] All channel switches update URL
- [ ] Direct URL access loads correct channel
- [ ] Browser navigation works bidirectionally  
- [ ] Invalid channels handled gracefully
- [ ] Test coverage > 90% for routing logic

---

*Routing must be URL-first: every channel must be directly accessible via URL.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
