# Prismatic Overview

Prismatic is a distributed browser automation system built with Phoenix/Elixir, leveraging LiveView
for real-time interactions, libcluster for node distribution, and horde for process distribution. It
supports multiple browser backends for different automation approaches.

## Key Features

- Multiple browser backend support (Playwright, crawlee, Tesla, Floki)
- Distributed process management with Horde
- Multiple initialization methods (IEx, Mix tasks, REST API)
- Domain-specific browser implementations
- Flexible form handling and navigation

## Architecture Overview

The system consists of several key components:

- Browser backends (pluggable automation engines)
- Core browser functionality (shared across implementations)
- Domain-specific browsers (website-specific implementations)
- Distribution management (node clustering and process management)

For detailed information, see:

- [Backend System](backends.html)
- [Browser Implementation](browser.html)
- [Distribution Guide](distribution.html)
- [REST API](api.html)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
