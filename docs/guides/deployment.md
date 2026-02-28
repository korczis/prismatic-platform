# Deployment Guide

## System Requirements

- Elixir 1.14+
- Erlang/OTP 25+
- Node.js 18+ (for Playwright)
- Redis (optional, for session storage)

## Environment Configuration

```elixir
config :prismatic,
  backend_defaults: %{
    playwright: [headless: true],
    crawlee: [concurrent_requests: 2],
    tesla: [adapter: Tesla.Adapter.Hackney],
    floki: []
  }
```

## Node Configuration

```elixir
config :libcluster,
  topologies: [
    prismatic: [
      strategy: Cluster.Strategy.Kubernetes.DNS,
      config: [
        service: "prismatic-headless",
        application_name: "prismatic"
      ]
    ]
  ]
```

## Health Monitoring

- Browser session metrics
- Memory usage tracking
- Process distribution stats
- Backend-specific health checks

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
