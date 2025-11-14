# PrismaticIrPvmWeb

Phoenix LiveView web interface for IR/PVM (Intermediate Representation / Process Virtual Machine).

## Features

- **Workflows Management**: Create, view, and manage IR workflow definitions
- **Execution Monitoring**: Track workflow execution history and status
- **Multi-tenancy**: Full tenant isolation for workflows and executions
- **Real-time Updates**: LiveView-powered real-time UI updates
- **Tailwind CSS + Flowbite**: Modern, responsive UI design

## Development

To start your Phoenix server:

  * Run `mix setup` to install and setup dependencies
  * Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4001`](http://localhost:4001) from your browser.

## Routes

- `/` - Home page with feature overview
- `/workflows` - List all workflows
- `/workflows/:id` - View workflow details
- `/workflows/:id/edit` - Edit workflow
- `/workflows/new` - Create new workflow
- `/executions` - List all executions
- `/executions/:id` - View execution details

## Testing

Run tests with:

```bash
mix test
```

## Learn more

  * Official website: https://www.phoenixframework.org/
  * Guides: https://hexdocs.pm/phoenix/overview.html
  * Docs: https://hexdocs.pm/phoenix
  * Forum: https://elixirforum.com/c/phoenix-forum
  * Source: https://github.com/phoenixframework/phoenix
