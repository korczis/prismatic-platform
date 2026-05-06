# Blackboard — UI Guide

## Routes

| Path | LiveView | Description |
|------|----------|-------------|
| `/hub/blackboards` | `PrismaticWeb.Blackboards.IndexLive` | List + filters + create |
| `/hub/blackboards/:id` | `PrismaticWeb.Blackboards.BoardLive` | Detail (Overview tab) |
| `/hub/blackboards/:id/tabs/:tab` | `PrismaticWeb.Blackboards.BoardLive` | Deep-link to specific tab |
| `/hub/dd/cases/:case_id/blackboard` | `PrismaticWeb.Blackboards.BoardLive` | Case-bound (auto-creates if missing) |

All routes live inside the existing `live_session :hub` block, so the
authenticated `:secure_authenticated_browser` pipeline + `:app` layout
+ `LocaleHook` + `SocialMetaHook` apply automatically.

## Index page

Cards-only grid (responsive 1/2/3 columns) with:
- Workspace, status, name-prefix, case_id filters
- "New board" inline form (toggle visibility)
- Real-time PubSub updates on `"blackboard:lobby"`
- Empty state with CTA

## Detail page (10 tabs)

| Tab | Filter | Notes |
|-----|--------|-------|
| Overview | — | sequence + active conflicts + health + entry counts + recent activity |
| Entries | type filter | grid of `entry_card` |
| Evidence | type=:evidence | filtered grid |
| Hypotheses | type=:hypothesis | filtered grid |
| Decisions | type=:decision | filtered grid |
| Tasks | type=:task | filtered grid |
| Conflicts | type=:conflict | side-by-side `conflict_panel` |
| Timeline | events | append-only event stream, descending |
| Agents | provenance group | per-agent activity |
| Settings | board metadata | archive button |

Tab switching is via `phx-click="switch_tab"` and (for non case-bound
routes) URL update via `push_patch`. Tabs deep-link via the
`/tabs/:tab` route, which is part of the same LiveView mount (no
remount cost).

## Components

In `apps/prismatic_web/lib/prismatic_web/components/blackboard_components.ex`:

- `entry_card/1` — single entry summary
- `entry_type_badge/1` — colored chip per entry type
- `board_health_badge/1` — colored health pill
- `provenance_badge/1` — agent/human/system pill
- `confidence_meter/1` — float-to-bar
- `timeline_event/1` — single event in timeline
- `conflict_panel/1` — conflict with side-by-side related entries
- `empty_state/1` — graceful no-data state

All Tailwind+Flowbite, dark mode (`bg-gray-950`/`text-white`/`border-white/5`).
No inline styles, no custom CSS.

## Append entry form

Inline form on the board detail page with:
- Type selector (10 options)
- Single primary text input (statement / summary / title / verdict / etc.)
- Server-side body validation per type
- Real-time error display
- Auto-close on success

Future enhancement: type-specific multi-field forms for evidence
direction/reliability, task assignee/due_at, etc.

## Real-time

`mount/3` subscribes to `"blackboard:#{board_id}"`. `handle_info/2`
covers:
- `{:entry_appended, entry}` → reload entries + events + snapshot
- `{:entry_updated, entry}` → reload entries
- `{:entry_resolved, entry}` → reload all
- `{:snapshot_created, snapshot}` → assign
- `{:board_archived, board, snapshot}` → assign
- `{:board_attached_to_case, board}` → assign

Index `mount/3` subscribes to `"blackboard:lobby"`:
- `{:board_created, board}` → stream_insert at top (filtered)
- `{:board_archived, board}` → stream_insert (replace)

## Accessibility

- Tab buttons use `role="tablist"`/`aria-selected`
- All buttons typed (`type="button"`)
- Time tags use `<time datetime="...">`
- Empty/loading states present
- Color-only signals always paired with text (status badges, health pills)

## Mobile

Grid collapses to 1 column under `md`. Tabs use `overflow-x-auto`. All
filter controls stack vertically on small viewports.
