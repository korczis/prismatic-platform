defmodule PrismaticWeb.ButtonExtractorTest do
  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @moduledoc """
  STEP 3 - UI Button Inventory Extractor

  Mounts LiveView routes and extracts all interactive elements:
  - Buttons with phx-click
  - Links with phx-click
  - Forms with phx-submit/phx-change
  - Dropdowns with data-dropdown-toggle
  """

  @routes_file "tmp/contracts/routes_categorized.json"
  @output_file "tmp/ui/buttons.json"

  def extract_all_buttons do
    {:ok, content} = File.read(@routes_file)
    {:ok, data} = Jason.decode(content)

    # Get LiveView routes without parameters
    liveview_routes = data["liveview"]
    |> Enum.reject(fn r -> String.contains?(r["path"], ":") end)
    |> Enum.take(20) # Test with first 20 routes

    IO.puts("\n=== Extracting buttons from #{length(liveview_routes)} LiveView routes ===\n")

    inventory = liveview_routes
    |> Enum.map(fn route ->
      extract_from_route(route["path"])
    end)
    |> Enum.reject(&is_nil/1)

    # Save to JSON
    File.mkdir_p!("tmp/ui")
    output = Jason.encode!(inventory, pretty: true)
    File.write!(@output_file, output)

    IO.puts("\n✅ Button inventory saved to #{@output_file}")
    IO.puts("Total routes analyzed: #{length(inventory)}")

    total_buttons = Enum.reduce(inventory, 0, fn item, acc ->
      acc + length(item["buttons"]) + length(item["links_with_phx_click"]) +
            length(item["forms"]) + length(item["dropdowns"])
    end)

    IO.puts("Total interactive elements: #{total_buttons}")

    inventory
  end

  defp extract_from_route(path) do
    conn = build_conn()

    case live(conn, path) do
      {:ok, view, html} ->
        IO.puts("✓ #{path}")

        elements = parse_html_for_interactive_elements(html)

        %{
          "route" => path,
          "buttons" => elements.buttons,
          "links_with_phx_click" => elements.links_with_phx_click,
          "forms" => elements.forms,
          "dropdowns" => elements.dropdowns,
          "total_interactive" => elements.total_interactive
        }

      {:error, {:redirect, %{to: redirect_path}}} ->
        IO.puts("↻ #{path} → #{redirect_path}")
        nil

      {:error, {:live_redirect, %{to: redirect_path}}} ->
        IO.puts("⇒ #{path} → #{redirect_path}")
        nil

      {:error, reason} ->
        IO.puts("✗ #{path} - Error: #{inspect(reason)}")
        nil
    end
  end

  defp parse_html_for_interactive_elements(html) do
    {:ok, document} = Floki.parse_document(html)

    buttons = Floki.find(document, "button")
    |> Enum.map(fn element ->
      %{
        "text" => Floki.text(element) |> String.trim() |> String.slice(0..50),
        "phx_click" => Floki.attribute(element, "phx-click") |> List.first(),
        "phx_value" => extract_phx_values(element),
        "data_test" => Floki.attribute(element, "data-test") |> List.first(),
        "type" => Floki.attribute(element, "type") |> List.first() || "button"
      }
    end)
    |> Enum.reject(fn btn -> is_nil(btn["phx_click"]) end) # Only buttons with phx-click

    links = Floki.find(document, "a[phx-click]")
    |> Enum.map(fn element ->
      %{
        "text" => Floki.text(element) |> String.trim() |> String.slice(0..50),
        "phx_click" => Floki.attribute(element, "phx-click") |> List.first(),
        "phx_value" => extract_phx_values(element),
        "href" => Floki.attribute(element, "href") |> List.first()
      }
    end)

    forms = Floki.find(document, "form")
    |> Enum.map(fn element ->
      %{
        "phx_submit" => Floki.attribute(element, "phx-submit") |> List.first(),
        "phx_change" => Floki.attribute(element, "phx-change") |> List.first(),
        "action" => Floki.attribute(element, "action") |> List.first(),
        "inputs" => Floki.find(element, "input") |> length()
      }
    end)
    |> Enum.reject(fn form -> is_nil(form["phx_submit"]) and is_nil(form["phx_change"]) end)

    dropdowns = Floki.find(document, "[data-dropdown-toggle]")
    |> Enum.map(fn element ->
      %{
        "text" => Floki.text(element) |> String.trim() |> String.slice(0..50),
        "toggle_id" => Floki.attribute(element, "data-dropdown-toggle") |> List.first(),
        "phx_click" => Floki.attribute(element, "phx-click") |> List.first()
      }
    end)

    %{
      buttons: buttons,
      links_with_phx_click: links,
      forms: forms,
      dropdowns: dropdowns,
      total_interactive: length(buttons) + length(links) + length(forms) + length(dropdowns)
    }
  end

  defp extract_phx_values(element) do
    element
    |> Floki.attribute(~r/^phx-value-/)
    |> Enum.map(fn {attr, value} ->
      key = String.replace(attr, "phx-value-", "")
      {key, value}
    end)
    |> Map.new()
  end

  test "extract buttons from all LiveView routes" do
    inventory = extract_all_buttons()

    assert File.exists?(@output_file)
    assert length(inventory) > 0
  end
end
