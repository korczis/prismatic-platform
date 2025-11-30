defmodule Mix.Tasks.Adr.Status do
  @moduledoc """
  Update ADR status with validation.

  ## Usage

      mix adr.status 32 accepted
      mix adr.status 32 deprecated
      mix adr.status 32 superseded --superseded-by 33

  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "Update ADR status"

  @impl Mix.Task
  @spec run(OptionParser.argv()) :: :ok | no_return()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, args, []} =
      OptionParser.parse(args,
        strict: [superseded_by: :integer]
      )

    case args do
      [number_str, new_status_str] ->
        number = String.to_integer(number_str)
        new_status = String.to_existing_atom(new_status_str)

        case ADR.get_adr_by_number(number) do
          nil ->
            Mix.raise("ADR-#{number} not found")

          adr ->
            update_status(adr, new_status, opts)
        end

      _ ->
        Mix.raise("Usage: mix adr.status <number> <status>")
    end
  end

  @spec update_status(map(), atom(), keyword()) :: :ok
  defp update_status(adr, new_status, opts) do
    updates = %{status: new_status}

    updates =
      if new_status == :superseded && Map.get(opts, :superseded_by) do
        superseding_adr = ADR.get_adr_by_number(Map.get(opts, :superseded_by))

        if superseding_adr do
          Map.put(updates, :superseded_by_id, superseding_adr.id)
        else
          Mix.raise("Superseding ADR-#{Map.get(opts, :superseded_by)} not found")
        end
      else
        updates
      end

    case ADR.transition_status(adr, new_status) do
      {:ok, updated_adr} ->
        if Map.has_key?(updates, :superseded_by_id) do
          ADR.update_adr(updated_adr, %{superseded_by_id: updates.superseded_by_id})
        end

        Mix.shell().info("\n✅ ADR-#{adr.number} status updated: #{adr.status} → #{new_status}\n")

      {:error, :invalid_transition} ->
        Mix.shell().error("\n❌ Invalid status transition: #{adr.status} → #{new_status}\n")
        print_valid_transitions(adr.status)

      {:error, changeset} ->
        Mix.shell().error("\n❌ Update failed: #{inspect(changeset.errors)}\n")
    end
  end

  @spec print_valid_transitions(atom()) :: :ok
  defp print_valid_transitions(current_status) do
    valid_next =
      case current_status do
        :draft -> [:proposed, :accepted, :rejected]
        :proposed -> [:accepted, :rejected, :draft]
        :accepted -> [:deprecated, :superseded]
        :deprecated -> [:superseded]
        _ -> []
      end

    if length(valid_next) > 0 do
      Mix.shell().info("Valid transitions from #{current_status}: #{Enum.join(valid_next, ", ")}")
    end
  end
end
