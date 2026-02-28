# CLAUDE.md - Social UI

## Overview

`social_ui` provides UI components and views for social media dashboards, analytics displays, and monitoring interfaces.

## Purpose

- **Dashboard Components** - Social analytics widgets
- **Feed Views** - Social feed displays
- **Analytics Charts** - Engagement visualizations
- **Profile Cards** - Social profile displays
- **Timeline Views** - Activity timelines

## Key Components

| Component | Purpose |
|-----------|---------|
| `SocialUI.Dashboard` | Main dashboard layout |
| `SocialUI.FeedComponent` | Social feed display |
| `SocialUI.AnalyticsChart` | Charts and graphs |
| `SocialUI.ProfileCard` | User profile cards |

## Usage

```elixir
# In LiveView
def render(assigns) do
  ~H"""
  <SocialUI.Dashboard>
    <SocialUI.FeedComponent feed={@feed} />
    <SocialUI.AnalyticsChart data={@analytics} />
  </SocialUI.Dashboard>
  """
end
```

## Components

- Feed viewer with infinite scroll
- Engagement metrics display
- Sentiment indicators
- Platform icons and badges
- Timeline visualization

## Dependencies

- `social_core` - Core social utilities
- `prismatic_web` - Web framework
- `phoenix_live_view` - LiveView

## Configuration

```elixir
config :social_ui,
  theme: :light,
  default_page_size: 25
```

## Testing

```bash
cd apps/social_ui
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
