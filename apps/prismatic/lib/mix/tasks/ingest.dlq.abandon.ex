defmodule Mix.Tasks.Ingest.Dlq.Abandon do
  @shortdoc "Marks a dead-letter-queue envelope as permanently unrecoverable"

  @moduledoc """
  Mark a row in `ingest_outbox_dlq` as abandoned — the operator's assertion
  that this envelope cannot be retried safely and should never re-enter the
  outbox. The row stays in the DLQ table for audit; `abandoned_at`,
  `abandon_reason`, and `abandon_actor` are set.

  This is a **force-a-decision** action. Abandoning is deliberately
  harder to undo than replaying: `mix ingest.dlq.replay` refuses to touch
  abandoned rows, so reversing an abandon requires a direct DB update —
  documented in `docs/executive/CONSISTENCY_MODEL.md` §5.5.

  ## Usage

      mix ingest.dlq.abandon --id 42 \\
        --reason "envelope references deleted domain" \\
        --actor "ops@example.com"

  ## Options

  All three are required.

    * `--id`     — the `ingest_outbox_dlq.id` to abandon.
    * `--reason` — free-text justification. Ends up in `abandon_reason`
      column, persisted forever for audit. Be specific — future operators
      will read this to understand why the decision was made.
    * `--actor`  — operator identifier (email, username, or `ops/cli`).

  ## Exit codes

    * `0` — abandon succeeded.
    * `1` — row not found, validation failure, or DB error.

  ## See also

    * `mix ingest.dlq.replay` — the alternative: fix the bug and retry.
  """

  use Mix.Task

  alias PrismaticCore.Ingest.Dlq

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          id: :integer,
          reason: :string,
          actor: :string
        ]
      )

    with {:ok, id} <- require_opt(opts, :id),
         {:ok, reason} <- require_nonempty(opts, :reason),
         {:ok, actor} <- require_nonempty(opts, :actor) do
      apply_abandon(id, reason, actor)
    else
      {:error, message} -> usage_error(message)
    end
  end

  defp apply_abandon(id, reason, actor) do
    case Dlq.abandon(id, reason, actor, repo: repo()) do
      {:ok, record} ->
        Mix.shell().info(
          "[ingest.dlq.abandon] abandoned dlq ##{record.id} " <>
            "(envelope=#{record.envelope_id}, domain=#{record.domain}, " <>
            "actor=#{record.abandon_actor}, at=#{DateTime.to_iso8601(record.abandoned_at)})"
        )

      {:error, :not_found} ->
        Mix.shell().error("[ingest.dlq.abandon] dlq row ##{id} not found")
        Mix.raise("ingest.dlq.abandon: aborted")

      {:error, %Ecto.Changeset{} = cs} ->
        Mix.shell().error("[ingest.dlq.abandon] validation failed: #{inspect(format_errors(cs))}")

        Mix.raise("ingest.dlq.abandon: aborted")

      {:error, reason} ->
        Mix.shell().error("[ingest.dlq.abandon] abandon failed: #{inspect(reason)}")
        Mix.raise("ingest.dlq.abandon: aborted")
    end
  end

  defp require_opt(opts, key) do
    case Keyword.fetch(opts, key) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, "--#{key} is required"}
    end
  end

  defp require_nonempty(opts, key) do
    with {:ok, value} <- require_opt(opts, key) do
      case String.trim(value) do
        "" -> {:error, "--#{key} must be a non-empty string"}
        trimmed -> {:ok, trimmed}
      end
    end
  end

  defp usage_error(message) do
    Mix.shell().error("[ingest.dlq.abandon] #{message}")

    Mix.shell().error("Usage: mix ingest.dlq.abandon --id <N> --reason \"...\" --actor \"...\"")

    Mix.raise("ingest.dlq.abandon: invalid arguments")
  end

  defp format_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end

  defp repo do
    Application.get_env(:prismatic_core, :repo, Prismatic.Repo)
  end
end
