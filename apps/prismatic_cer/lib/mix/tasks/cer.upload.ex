defmodule Mix.Tasks.Cer.Upload do
  @moduledoc """
  Friendly shortcut for uploading CER reports to production.

  This is a shortcut alias for `mix cer.upload_reports`.

  ## Usage

      # Upload latest report
      mix cer:upload

      # Upload specific report by case ID
      mix cer:upload CASE-ID

      # Upload all reports from today
      mix cer:upload --today

      # Dry run (show what would be uploaded)
      mix cer:upload --dry-run

  ## Examples

      mix cer:upload
      mix cer:upload 20251210T043442.239149Z-SUP-00014915
      mix cer:upload --today
      mix cer:upload --dry-run
  """

  use Mix.Task

  @shortdoc "Quick upload of CER reports (alias for cer.upload_reports)"

  @impl Mix.Task
  def run(args) do
    # Delegate to the main upload task
    Mix.Task.run("cer.upload_reports", args)
  end
end
