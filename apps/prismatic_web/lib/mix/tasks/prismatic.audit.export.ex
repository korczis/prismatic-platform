defmodule Mix.Tasks.Prismatic.Audit.Export do
  @moduledoc """
  Exports audit events.

  ## Usage

      mix prismatic.audit.export <format> <file_path>
  """

  use Mix.Task

  alias PrismaticWeb.Accounts.AuditEvent
  alias PrismaticWeb.Accounts.AuditExport
  alias PrismaticWeb.Repo

  @impl Mix.Task
  @spec run([String.t()]) :: :ok | {:error, term()}
  def run([format, file_path]) do
    import Ecto.Query

    Mix.Task.run("app.start")

    events = Repo.all(from(a in AuditEvent, limit: 10_000))

    content =
      case format do
        "ndjson" -> AuditExport.to_ndjson(events)
        "csv" -> AuditExport.to_csv(events)
      end

    File.write!(file_path, content)
    Mix.shell().info("Exported #{length(events)} events to #{file_path}")
  end

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_) do
    Mix.shell().error("Usage: mix prismatic.audit.export <format> <file_path>")
  end
end
