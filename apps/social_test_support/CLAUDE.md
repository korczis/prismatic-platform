# CLAUDE.md - Social Test Support

## Overview

`social_test_support` provides testing utilities, mocks, and fixtures for testing social media integrations.

## Purpose

- **Mock Servers** - Fake API endpoints
- **Fixtures** - Sample social data
- **Test Helpers** - Common test utilities
- **VCR Recording** - Record and replay API calls

## Key Modules

| Module | Purpose |
|--------|---------|
| `SocialTestSupport` | Main API |
| `SocialTestSupport.Mocks` | Mock implementations |
| `SocialTestSupport.Fixtures` | Test data fixtures |
| `SocialTestSupport.VCR` | API recording/replay |

## Usage

```elixir
# In test setup
use SocialTestSupport

setup do
  # Start mock server
  {:ok, mock} = SocialTestSupport.start_mock(:twitter)

  # Load fixtures
  tweets = SocialTestSupport.Fixtures.load(:tweets)

  {:ok, mock: mock, tweets: tweets}
end

test "fetches tweets", %{mock: mock} do
  # Configure mock response
  SocialTestSupport.Mocks.expect(mock, :search, fn _query ->
    {:ok, [%{id: "1", text: "Test tweet"}]}
  end)

  # Test your code
  {:ok, results} = MyModule.search_tweets("test")
  assert length(results) == 1
end
```

## Fixtures Available

- Sample tweets
- LinkedIn profiles
- Facebook posts
- Instagram media
- User accounts

## Dependencies

- `social_core` - Core social utilities
- `mox` - Mock library

## Testing

```bash
cd apps/social_test_support
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
