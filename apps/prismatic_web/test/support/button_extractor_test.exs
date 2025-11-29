defmodule PrismaticWeb.ButtonExtractorTest do
  @moduledoc """
  STEP 3 - UI Button Inventory Extractor

  Mounts LiveView routes and extracts all interactive elements:
  - Buttons with phx-click
  - Links with phx-click
  - Forms with phx-submit/phx-change
  - Dropdowns with data-dropdown-toggle
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @routes_file "tmp/contracts/routes_categorized.json"
  @output_file "tmp/ui/buttons.json"

  def extract_all_buttons do
    {:ok, content} = File.read(@routes_file)
    {:ok, data} = Jason.decode(content)

    # Get LiveView routes without parameters
    liveview_routes =
      data
      |> Map.get("liveview", [])
      |> Enum.reject(fn r -> String.contains?(Map.get(r, "path", ""), ":") end)
      # Test with first 20 routes
      |> Enum.take(20)

    IO.puts("\n=== Extracting buttons from #{length(liveview_routes)} LiveView routes ===\n")

    inventory =
      liveview_routes
      |> Enum.map(fn route ->
        extract_from_route(Map.get(route, "path"))
      end)
      |> Enum.reject(&is_nil/1)

    # Save to JSON
    File.mkdir_p!("tmp/ui")
    output = Jason.encode!(inventory, pretty: true)
    File.write!(@output_file, output)

    IO.puts("\n✅ Button inventory saved to #{@output_file}")
    IO.puts("Total routes analyzed: #{length(inventory)}")

    total_buttons =
      Enum.reduce(inventory, 0, fn item, acc ->
        acc + length(Map.get(item, "buttons", [])) + length(Map.get(item, "links_with_phx_click", [])) +
          length(Map.get(item, "forms", [])) + length(Map.get(item, "dropdowns", []))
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

    buttons =
      document
      |> Floki.find("button")
      |> Enum.map(fn element ->
        %{
          "text" => element |> Floki.text() |> String.trim() |> String.slice(0..50),
          "phx_click" => element |> Floki.attribute("phx-click") |> List.first(),
          "phx_value" => extract_phx_values(element),
          "data_test" => element |> Floki.attribute("data-test") |> List.first(),
          "type" => element |> Floki.attribute("type") |> List.first() || "button"
        }
      end)
      # Only buttons with phx-click
      |> Enum.reject(fn btn -> is_nil(Map.get(btn, "phx_click")) end)

    links =
      document
      |> Floki.find("a[phx-click]")
      |> Enum.map(fn element ->
        %{
          "text" => element |> Floki.text() |> String.trim() |> String.slice(0..50),
          "phx_click" => element |> Floki.attribute("phx-click") |> List.first(),
          "phx_value" => extract_phx_values(element),
          "href" => element |> Floki.attribute("href") |> List.first()
        }
      end)

    forms =
      document
      |> Floki.find("form")
      |> Enum.map(fn element ->
        %{
          "phx_submit" => element |> Floki.attribute("phx-submit") |> List.first(),
          "phx_change" => element |> Floki.attribute("phx-change") |> List.first(),
          "action" => element |> Floki.attribute("action") |> List.first(),
          "inputs" => element |> Floki.find("input") |> length()
        }
      end)
      |> Enum.reject(fn form -> is_nil(Map.get(form, "phx_submit")) and is_nil(Map.get(form, "phx_change")) end)

    dropdowns =
      document
      |> Floki.find("[data-dropdown-toggle]")
      |> Enum.map(fn element ->
        %{
          "text" => element |> Floki.text() |> String.trim() |> String.slice(0..50),
          "toggle_id" => element |> Floki.attribute("data-dropdown-toggle") |> List.first(),
          "phx_click" => element |> Floki.attribute("phx-click") |> List.first()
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
    |> Map.new(fn {attr, value} ->
      key = String.replace(attr, "phx-value-", "")
      {key, value}
    end)
  end

  test "extract buttons from all LiveView routes" do
    inventory = extract_all_buttons()

    assert File.exists?(@output_file)
    assert length(inventory) > 0
  end
end
