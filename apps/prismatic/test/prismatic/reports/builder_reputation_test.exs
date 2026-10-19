defmodule Prismatic.Reports.BuilderReputationTest do
  @moduledoc """
  The reputation section of `Prismatic.Reports.Builder`, rendered from in-memory
  sections: no database.

  The czech_media connector returns `{:error, _}` when it read no source and `nil`
  sentiment when it scored nothing. A failed fetch used to render as "No media
  coverage found." and a fetch that never ran did too; neither is a clean record.

  Separate from `builder_test.exs`, which does not compile on main (its `doctest`
  picks up non-runnable `iex>` examples) and whose `compile_report_data/2` tests
  need a `data_source_results` table that no migration creates.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Investigations.{Investigation, Template}
  alias Prismatic.Reports.Builder

  @moduletag :capture_log

  @fallback %{template: "/nonexistent/report.html.eex"}

  test "a failed media fetch is 'could not be checked', not 'no coverage'" do
    html =
      render_reputation([],
        failures: [~s(Connector failed: {:all_sources_failed, [%{source: "idnes"}]})]
      )

    assert html =~ "Media coverage could not be checked"
    assert html =~ "Connector failed: {:all_sources_failed"
    refute html =~ "No media coverage found"
    refute html =~ "Found 0 media mentions"
  end

  test "a media fetch that never ran is 'not checked'" do
    html = render_reputation([])

    assert html =~ "Media coverage was not checked."
    refute html =~ "No media coverage found"
  end

  test "an unscored fetch reads 'not measured' and names the sources not read" do
    # String keys, as processed_data comes back from jsonb.
    fetch = %{
      "total_mentions" => 2,
      "complete" => false,
      "metrics" => %{"avg_sentiment" => nil, "scored_mentions" => 0},
      "sources_failed" => [%{"source" => "novinky", "reason" => "http_error", "status" => 503}],
      "sources_degraded" => [
        %{"source" => "idnes", "reason" => "parse_failed", "detail" => "bad <html>"}
      ]
    }

    html = render_reputation([fetch])

    assert html =~ "Found 2 media mentions"
    assert html =~ "Average sentiment: not measured"
    assert html =~ "Partial coverage."
    assert html =~ "novinky (http_error, 503): not read"
    assert html =~ "idnes (parse_failed, bad &lt;html&gt;): partly read"
    refute html =~ "Average sentiment: 0"
  end

  test "a malformed stored mention count does not fail the report" do
    good = %{"total_mentions" => 2, "complete" => true, "metrics" => %{}}
    malformed = %{"total_mentions" => "many", "complete" => true, "metrics" => %{}}

    html = render_reputation([good, malformed])

    assert html =~ "Found 2 media mentions"
  end

  test "a scored fetch reports its mention count and its average" do
    fetch = %{
      total_mentions: 3,
      complete: true,
      metrics: %{avg_sentiment: -0.5, scored_mentions: 2},
      sources_failed: [],
      sources_degraded: []
    }

    html = render_reputation([fetch])

    assert html =~ "Found 3 media mentions"
    assert html =~ "Average sentiment: -0.5"
    refute html =~ "Partial coverage."
  end

  test "a failed fetch next to a completed one is still reported" do
    fetch = %{total_mentions: 1, metrics: %{avg_sentiment: 0.5, scored_mentions: 1}}

    html = render_reputation([fetch], failures: ["Connector failed: :no_sources"])

    assert html =~ "Found 1 media mentions"
    assert html =~ "1 media search(es) failed."
    assert html =~ "Connector failed: :no_sources"
  end

  test "averages several fetches by the mentions each one scored" do
    fetches = [
      %{total_mentions: 4, metrics: %{avg_sentiment: -1.0, scored_mentions: 3}},
      %{total_mentions: 1, metrics: %{avg_sentiment: 1.0, scored_mentions: 1}},
      %{total_mentions: 5, metrics: %{avg_sentiment: nil, scored_mentions: 0}}
    ]

    html = render_reputation(fetches)

    # (-1.0 * 3 + 1.0 * 1) / 4; the unscored fetch adds mentions, not a reading.
    assert html =~ "Found 10 media mentions"
    assert html =~ "Average sentiment: -0.5"
  end

  test "a stored 0.0 average without scored_mentions is not a measurement" do
    # The connector's earlier contract reported 0.0 whether or not anything was scored.
    html = render_reputation([%{"total_mentions" => 0, "metrics" => %{"avg_sentiment" => 0.0}}])

    assert html =~ "Average sentiment: not measured"
  end

  test "render_html/3 takes keyword options, as generate/3 passes them" do
    # generate/1 passes its default [] through; Map.get/2 raised BadMapError on it.
    {investigation, data} = report([], failures: ["Connector failed: :no_sources"])

    assert {:ok, html} =
             Builder.render_html(investigation, data, template: @fallback.template)

    assert html =~ "Media coverage could not be checked"
  end

  test "the default template renders the reputation section" do
    # The template called render_section_content/1 as a local function, so it never
    # compiled and every report through it failed with :template_render_failed.
    {investigation, data} = report([], failures: ["Connector failed: :no_sources"])

    assert {:ok, html} = Builder.render_html(investigation, data, [])
    assert html =~ "Media coverage could not be checked"
    assert html =~ investigation.target_value
  end

  # Renders one reputation section through the fallback template. `fetches` are the
  # completed czech_media processed_data maps; `failures:` the failed fetches' errors.
  defp render_reputation(fetches, opts \\ []) do
    {investigation, data} = report(fetches, opts)
    assert {:ok, html} = Builder.render_html(investigation, data, @fallback)
    html
  end

  defp report(fetches, opts) do
    investigation = %Investigation{
      id: Ecto.UUID.generate(),
      target_value: "Firma X s.r.o.",
      target_type: "company",
      status: "completed",
      metadata: %{},
      template: %Template{
        id: Ecto.UUID.generate(),
        slug: "company_due_diligence",
        name: "Company Due Diligence Report",
        category: "legal",
        report_sections: [],
        metadata: %{"template" => "default/investigation_report.html.eex"}
      }
    }

    section = %{
      id: "reputation",
      title: "Reputation",
      order: 1,
      source_data: %{"czech_media" => fetches},
      source_failures: %{"czech_media" => Keyword.get(opts, :failures, [])},
      findings: []
    }

    data = %{
      investigation: %{id: investigation.id},
      template: %{name: investigation.template.name},
      sections: [section],
      metadata: %{generated_at: DateTime.utc_now(), format_version: "1.0.0"}
    }

    {investigation, data}
  end
end
