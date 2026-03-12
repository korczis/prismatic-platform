+++
title = "Retry"
weight = 50

[extra]
description = "A fault tolerance pattern that automatically re-attempts failed operations with configurable backoff strategies, preventing transient failures from becoming permanent errors."
category = "api"
related_terms = ["throttling", "request-rate", "status-code", "sla", "supervision-strategy"]
tags = ["retry", "fault-tolerance", "backoff", "resilience", "http", "api", "transient-errors"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Retry with exponential backoff and jitter prevents thundering herd problems, with Prismatic Platform implementing configurable retry policies for all external API interactions."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Retry", "backoff", "fault tolerance", "resilience", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Retry - Prismatic Platform"
word_count = 880
see_also = ["capabilities", "architecture"]
+++

## Definition

A **retry** is an automatic re-attempt of a failed operation based on the assumption that the failure was transient and may succeed on a subsequent try. Common transient failures include network timeouts, connection resets, temporary service unavailability (HTTP 503), and rate limit responses (HTTP 429). Retry logic is a fundamental resilience pattern that prevents brief infrastructure hiccups from cascading into user-visible errors.

However, naive retry implementations (immediate retry with no delay) can make problems worse by amplifying load on an already-stressed system. Effective retry requires backoff (increasing delays between attempts), jitter (randomization to prevent synchronized retries from many clients), and a maximum attempt limit to prevent infinite loops.

## Technical Deep Dive

Backoff strategies range from simple to sophisticated. **Constant backoff** waits the same duration between each retry. **Linear backoff** increases the delay by a fixed increment. **Exponential backoff** doubles the delay on each attempt (e.g., 100ms, 200ms, 400ms, 800ms). **Exponential backoff with jitter** adds randomness to prevent the "thundering herd" problem where many clients retry at exactly the same time.

The choice of which failures to retry is critical. Retrying a 400 Bad Request is pointless -- the request is malformed and will fail every time. Retrying a 500 Internal Server Error may work if the error was caused by a transient condition. Retrying a 429 Too Many Requests should respect the `Retry-After` header.

Circuit breakers complement retries by stopping retry attempts when a service is clearly down, preventing wasted resources and allowing the service time to recover.

## Usage in Prismatic Platform

All OSINT tool adapters that make external HTTP calls use Tesla middleware with configurable retry policies. Each adapter specifies its retry configuration based on the external API's characteristics -- APIs with strict rate limits get longer backoff periods, while highly-available services use shorter intervals.

The DD pipeline's fetch phase retries on network errors but not on data validation errors. The API gateway returns `Retry-After` headers when enforcing rate limits, guiding client retry behavior.

## Code Examples

```elixir
defmodule PrismaticOsintCore.RetryPolicy do
  @moduledoc """
  Configurable retry policy for external API calls.
  Supports exponential backoff with jitter.
  """

  @type config :: %{
    max_attempts: pos_integer(),
    base_delay_ms: pos_integer(),
    max_delay_ms: pos_integer(),
    jitter: boolean(),
    retryable_statuses: list(pos_integer())
  }

  @default_config %{
    max_attempts: 3,
    base_delay_ms: 200,
    max_delay_ms: 10_000,
    jitter: true,
    retryable_statuses: [429, 500, 502, 503, 504]
  }

  @spec execute((() -> {:ok, term()} | {:error, term()}), config()) :: {:ok, term()} | {:error, term()}
  def execute(fun, config \\ @default_config) do
    do_execute(fun, config, 1)
  end

  defp do_execute(fun, %{max_attempts: max} = config, attempt) when attempt <= max do
    case fun.() do
      {:ok, _} = success -> success
      {:error, {:http_status, status}} = error ->
        if status in config.retryable_statuses and attempt < max do
          delay = compute_delay(config, attempt)
          Process.sleep(delay)
          do_execute(fun, config, attempt + 1)
        else
          error
        end
      {:error, :timeout} when attempt < max ->
        delay = compute_delay(config, attempt)
        Process.sleep(delay)
        do_execute(fun, config, attempt + 1)
      error -> error
    end
  end

  defp do_execute(_fun, _config, _attempt), do: {:error, :max_retries_exceeded}

  defp compute_delay(%{base_delay_ms: base, max_delay_ms: max, jitter: jitter}, attempt) do
    exponential = min(base * Integer.pow(2, attempt - 1), max)
    if jitter, do: :rand.uniform(exponential), else: exponential
  end
end
```

## Best Practices

1. **Always use backoff** -- immediate retries amplify load on failing systems and make recovery harder.
2. **Add jitter to prevent thundering herd** -- randomized delays ensure retrying clients do not synchronize.
3. **Set maximum attempts** -- unbounded retries can hang requests indefinitely; 3-5 attempts is typical.
4. **Only retry transient failures** -- retrying permanent errors (400, 404, 422) wastes resources.
5. **Log retry attempts** -- visibility into retry rates reveals systemic reliability issues.
6. **Respect Retry-After headers** -- when the server tells you when to retry, honor that guidance.

## Related Terms

- **Throttling** -- the server-side mechanism that triggers client retries
- **Status Code** -- HTTP status codes that indicate retryable vs. permanent failures
- **SLA** -- service level agreements that account for retry-masked failures
- **Supervision Strategy** -- OTP's process-level retry mechanism

## See Also

- [OSINT Tool Adapters](/osint/) -- retry-enabled external API integration
- [Resilience Patterns](/architecture/) -- comprehensive fault tolerance strategies

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
