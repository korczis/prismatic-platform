defmodule Mix.Tasks.Cer.UploadReports do
  @moduledoc """
  Upload CER audit reports to production.

  ## Usage

      # Upload latest report
      mix cer.upload_reports

      # Upload specific report by case ID
      mix cer.upload_reports CASE-ID

      # Upload all reports from today
      mix cer.upload_reports --today

      # Dry run (show what would be uploaded)
      mix cer.upload_reports --dry-run

  ## Examples

      mix cer.upload_reports
      mix cer.upload_reports 20251210T043442.239149Z-SUP-00014915
      mix cer.upload_reports --today
  """

  use Mix.Task
  require Logger

  @shortdoc "Upload CER reports to production"

  @default_reports_dir "apps/prismatic_cer/cer_reports"
  @production_url "https://prismatic-prod.fly.dev/api/cer/reports/upload"

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    case parse_args(args) do
      {:latest, opts} ->
        upload_latest_report(opts)

      {:specific, case_id, opts} ->
        upload_specific_report(case_id, opts)

      {:today, opts} ->
        upload_today_reports(opts)

      {:error, message} ->
        Mix.shell().error(message)
        exit({:shutdown, 1})
    end
  end

  # Private functions

  defp parse_args(args) do
    {opts, args, _} =
      OptionParser.parse(args,
        switches: [dry_run: :boolean, today: :boolean, verbose: :boolean],
        aliases: [d: :dry_run, t: :today, v: :verbose]
      )

    cond do
      Map.get(opts, :today) ->
        {:today, opts}

      length(args) == 1 ->
        {:specific, hd(args), opts}

      args == [] ->
        {:latest, opts}

      true ->
        {:error, "Invalid arguments. Usage: mix cer.upload_reports [CASE-ID] [--today] [--dry-run]"}
    end
  end

  defp upload_latest_report(opts) do
    case find_latest_report() do
      {:ok, {html_path, json_path}} ->
        Mix.shell().info("📤 Uploading latest report: #{Path.basename(html_path)}")
        upload_report_files(html_path, json_path, opts)

      {:error, :no_reports} ->
        Mix.shell().error("❌ No reports found in #{@default_reports_dir}")
        exit({:shutdown, 1})
    end
  end

  defp upload_specific_report(case_id, opts) do
    html_path = Path.join(@default_reports_dir, "#{case_id}.html")
    json_path = Path.join(@default_reports_dir, "#{case_id}.json")

    if File.exists?(html_path) and File.exists?(json_path) do
      Mix.shell().info("📤 Uploading report: #{case_id}")
      upload_report_files(html_path, json_path, opts)
    else
      Mix.shell().error("❌ Report not found: #{case_id}")
      exit({:shutdown, 1})
    end
  end

  defp upload_today_reports(opts) do
    today = Date.utc_today() |> Date.to_string() |> String.replace("-", "")

    reports =
      Path.join(@default_reports_dir, "#{today}*.html")
      |> Path.wildcard()
      |> Enum.map(fn html_path ->
        json_path = String.replace(html_path, ".html", ".json")
        if File.exists?(json_path), do: {html_path, json_path}, else: nil
      end)
      |> Enum.reject(&is_nil/1)

    case reports do
      [] ->
        Mix.shell().error("❌ No reports found for today")
        exit({:shutdown, 1})

      reports ->
        Mix.shell().info("📤 Found #{length(reports)} reports from today")

        Enum.each(reports, fn {html_path, json_path} ->
          Mix.shell().info("  - #{Path.basename(html_path)}")
          upload_report_files(html_path, json_path, opts)
        end)
    end
  end

  defp upload_report_files(html_path, json_path, opts) do
    if Map.get(opts, :dry_run) do
      Mix.shell().info("🔍 DRY RUN - Would upload:")
      Mix.shell().info("  HTML: #{html_path}")
      Mix.shell().info("  JSON: #{json_path}")
      {:ok, :dry_run}
    else
      do_upload(html_path, json_path, opts)
    end
  end

  defp do_upload(html_path, json_path, opts) do
    with {:ok, html_content} <- File.read(html_path),
         {:ok, json_content} <- File.read(json_path),
         {:ok, json_data} <- Jason.decode(json_content),
         {:ok, payload} <- build_upload_payload(html_content, json_data),
         {:ok, response} <- send_upload_request(payload, opts) do
      Mix.shell().info("✅ Upload successful!")
      Mix.shell().info("   Report ID: #{response["report_id"]}")
      Mix.shell().info("   Case ID: #{response["case_id"]}")
      Mix.shell().info("   Uploaded at: #{response["uploaded_at"]}")
      {:ok, response}
    else
      {:error, reason} ->
        Mix.shell().error("❌ Upload failed: #{inspect(reason)}")
        if Map.get(opts, :verbose), do: Mix.shell().error("   #{inspect(reason, pretty: true)}")
        exit({:shutdown, 1})
    end
  end

  defp build_upload_payload(html_content, json_data) do
    # Extract metadata from JSON data
    result = json_data["result"] || %{}
    case_id = json_data["case_id"]
    ico = result["ico"]
    analysis_type = json_data["analysis_type"] || "Supplier Vetting"

    payload = %{
      case_id: case_id,
      ico: ico,
      audit_type: analysis_type,
      depth: result["depth"] || "comprehensive",
      html_report: html_content,
      json_report: json_data,
      metadata: %{
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        platform: "prismatic_cer",
        version: "1.0"
      }
    }

    {:ok, payload}
  end

  defp send_upload_request(payload, opts) do
    api_key = get_api_key()

    if is_nil(api_key) do
      {:error, "CER_UPLOAD_API_KEY environment variable not set"}
    else
      url = System.get_env("CER_UPLOAD_URL") || @production_url

      if Map.get(opts, :verbose) do
        Mix.shell().info("🌐 Uploading to: #{url}")
      end

      case Req.post(url,
             json: payload,
             headers: [{"authorization", "Bearer #{api_key}"}],
             receive_timeout: 30_000
           ) do
        {:ok, %{status: 201, body: response_body}} ->
          {:ok, response_body}

        {:ok, %{status: status, body: response_body}} ->
          {:error, "HTTP #{status}: #{inspect(response_body)}"}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp get_api_key do
    System.get_env("CER_UPLOAD_API_KEY")
  end

  defp find_latest_report do
    reports =
      Path.join(@default_reports_dir, "*.html")
      |> Path.wildcard()
      |> Enum.sort(:desc)

    case reports do
      [] ->
        {:error, :no_reports}

      [latest_html | _] ->
        latest_json = String.replace(latest_html, ".html", ".json")

        if File.exists?(latest_json) do
          {:ok, {latest_html, latest_json}}
        else
          {:error, :no_reports}
        end
    end
  end
end
