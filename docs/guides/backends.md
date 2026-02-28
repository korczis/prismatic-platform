# Browser Backends

Prismatic supports multiple browser backends, each offering different capabilities and trade-offs.

## Available Backends

### Playwright Backend

- Full browser automation
- JavaScript execution
- Real browser rendering
- Best for complex web applications

### Crawlee Backend

- Integration with Node.js Crawlee.js
- Advanced web scraping capabilities
- Request queuing and management
- Automatic proxy rotation
- Browser and cheerio scraping

### Tesla Backend

- HTTP client-based operations
- REST API interactions
- Minimal resource usage

### Floki Backend

- HTML parsing operations
- Static content extraction
- Lowest resource overhead

## Implementing a Backend

Backends must implement the `Prismatic.Browsers.Backend` behaviour:

```elixir
defmodule Prismatic.Browsers.Backend do
  @callback start_browser(opts :: Keyword.t()) :: {:ok, browser_pid} | {:error, term()}
  @callback stop_browser(browser_pid) :: :ok | {:error, term()}
  @callback navigate_to(browser_pid, url :: String.t()) :: {:ok, response} | {:error, term()}
  @callback get_content(browser_pid) :: {:ok, String.t()} | {:error, term()}
  @callback execute_script(browser_pid, script :: String.t()) :: {:ok, term()} | {:error, term()}
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
