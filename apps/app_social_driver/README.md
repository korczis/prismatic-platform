# 🚗 Social Driver

> Browser-based automation for social media platforms requiring authenticated access.

## 🎯 Purpose

`social_driver` provides browser-based automation for social media platforms that lack official APIs or require authenticated user sessions for data extraction and interaction. It is built on top of the `prismatic_browser` framework.

## ✨ Key Features

- **Browser Automation**: Provides headless browser control for social media platforms.
- **Login Management**: Handles sessions and credentials for authenticated access.
- **Data Extraction**: Scrapes social media content, such as profiles and posts.
- **Action Automation**: Automates actions like, follow, and post.
- **Anti-Detection**: Implements strategies to avoid platform detection, such as human-like delays and mouse movement simulation.

## 🚀 Usage

### Starting a Session and Logging In

```elixir
# Start a browser session for Instagram
{:ok, session} = SocialDriver.start_session(:instagram)

# Login to the platform
:ok = SocialDriver.login(session, credentials)
```

### Extracting Data and Performing Actions

```elixir
# Extract a user's profile data
{:ok, profile} = SocialDriver.extract_profile(session, "username")

# Follow a user
:ok = SocialDriver.follow(session, "username")
```

### Closing the Session

```elixir
# Close the browser session
:ok = SocialDriver.close_session(session)
```

## 🧪 Development

### Running Tests

To run the tests for `app_social_driver`, use the following command:

```bash
mix test apps/app_social_driver
```

### Configuration

Configuration for `social_driver` is handled in the `config/config.exs` file:

```elixir
config :social_driver,
  browser: :chromium,
  headless: true,
  human_delay: {500, 2000}
```

---
_This README was improved by Gemini._