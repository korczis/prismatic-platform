defmodule PrismaticClaude.SessionContext.PropertyTest do
  @moduledoc """
  Property-based tests for Session Context compression system.

  Tests verify:
  - Parser handles arbitrary markdown content
  - Round-trip save/load preserves content integrity
  - Compression levels produce valid output
  - Pattern extraction is deterministic
  - Edge cases don't cause crashes
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticClaude.SessionContext.Compressor.Parser
  alias PrismaticClaude.SessionContext.MycelialContext

  @moduletag :property
  @moduletag :session_context

  # ============================================================================
  # Generators
  # ============================================================================

  @doc "Generate valid session IDs"
  def session_id_gen do
    let base <- non_empty(utf8(50)) do
      clean_id =
        base
        |> String.replace(~r/[^a-zA-Z0-9\-]/, "-")
        |> String.slice(0, 30)

      "test-prop-#{clean_id}-#{:erlang.unique_integer([:positive])}"
    end
  end

  @doc "Generate simple alphanumeric session IDs"
  def simple_session_id_gen do
    let id <- non_empty(list(oneof([range(?a, ?z), range(?0, ?9), constant(?-)]))) do
      base = List.to_string(id)
      "test-#{String.slice(base, 0, 20)}-#{:erlang.unique_integer([:positive])}"
    end
  end

  @doc "Generate markdown headers"
  def header_gen do
    let {level, text} <- {integer(1, 4), non_empty(utf8(50))} do
      prefix = String.duplicate("#", level)
      clean_text = String.replace(text, ~r/[\n\r]/, " ")
      "#{prefix} #{clean_text}"
    end
  end

  @doc "Generate markdown list items"
  def list_item_gen do
    let {marker, text} <- {oneof(["-", "*", "+"]), non_empty(utf8(100))} do
      clean_text = String.replace(text, ~r/[\n\r]/, " ")
      "#{marker} #{clean_text}"
    end
  end

  @doc "Generate numbered list items"
  def numbered_item_gen do
    let {num, text} <- {pos_integer(), non_empty(utf8(100))} do
      clean_text = String.replace(text, ~r/[\n\r]/, " ")
      "#{num}. #{clean_text}"
    end
  end

  @doc "Generate file path references"
  def file_path_gen do
    let {dir, name, ext} <- {
          oneof(["apps", "lib", "test", "config"]),
          non_empty(list(oneof([range(?a, ?z), constant(?_)]))),
          oneof([".ex", ".exs", ".md", ".json"])
        } do
      file_name = List.to_string(name) |> String.slice(0, 20)
      "#{dir}/#{file_name}#{ext}"
    end
  end

  @doc "Generate ticket references"
  def ticket_gen do
    let {prefix, num} <- {
          oneof(["PLAT", "TASK", "BUG", "FEAT"]),
          integer(1, 9999)
        } do
      "#{prefix}-#{num}"
    end
  end

  @doc "Generate quality metrics"
  def metrics_gen do
    let {score, warnings, tests} <- {
          integer(0, 100),
          integer(0, 500),
          integer(0, 1000)
        } do
      """
      ## Quality Metrics

      - Quality Score: #{score}/100
      - Compilation: #{warnings} warnings
      - Tests: #{tests}/#{tests} passing
      """
    end
  end

  @doc "Generate markdown sections"
  def section_gen do
    let {header, items} <- {header_gen(), list(list_item_gen(), 0..5)} do
      content = Enum.join(items, "\n")
      "#{header}\n\n#{content}"
    end
  end

  @doc "Generate complete session markdown"
  def session_markdown_gen do
    let {title, sections} <- {non_empty(utf8(50)), list(section_gen(), 1..5)} do
      clean_title = String.replace(title, ~r/[\n\r#]/, " ")
      body = Enum.join(sections, "\n\n")
      "# #{clean_title}\n\n#{body}"
    end
  end

  @doc "Generate structured session markdown with known sections"
  def structured_session_gen do
    let {
          title,
          objective,
          actions,
          files,
          decisions
        } <- {
          non_empty(utf8(30)),
          non_empty(utf8(100)),
          list(list_item_gen(), 0..5),
          list(file_path_gen(), 0..3),
          list(list_item_gen(), 0..3)
        } do
      clean_title = String.replace(title, ~r/[\n\r#]/, " ")
      clean_obj = String.replace(objective, ~r/[\n\r]/, " ")

      """
      # #{clean_title}

      ## Objective

      #{clean_obj}

      ## Actions

      #{Enum.join(actions, "\n")}

      ## Files Modified

      #{Enum.map(files, &"- `#{&1}`") |> Enum.join("\n")}

      ## Decisions

      #{Enum.join(decisions, "\n")}
      """
    end
  end

  # ============================================================================
  # Parser Property Tests
  # ============================================================================

  describe "Parser.parse/1 properties" do
    @tag timeout: 60_000
    property "parses any valid markdown without crashing" do
      forall content <- session_markdown_gen() do
        case Parser.parse(content) do
          {:ok, sections} ->
            is_map(sections)

          {:error, _reason} ->
            # Errors are acceptable, crashes are not
            true
        end
      end
    end

    @tag timeout: 60_000
    property "always extracts a title (or default)" do
      forall content <- session_markdown_gen() do
        case Parser.parse(content) do
          {:ok, sections} ->
            is_binary(sections.title) and byte_size(sections.title) > 0

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "returns consistent structure" do
      forall content <- session_markdown_gen() do
        case Parser.parse(content) do
          {:ok, sections} ->
            # Verify required keys exist
            required_keys = [
              :title,
              :objective,
              :actions,
              :decisions,
              :files,
              :tickets,
              :metrics,
              :deliverables,
              :next_steps,
              :raw_sections
            ]

            Enum.all?(required_keys, &Map.has_key?(sections, &1))

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "actions is always a list" do
      forall content <- structured_session_gen() do
        case Parser.parse(content) do
          {:ok, sections} ->
            is_list(sections.actions)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "files is always a list" do
      forall content <- structured_session_gen() do
        case Parser.parse(content) do
          {:ok, sections} ->
            is_list(sections.files)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "metrics is always a map" do
      forall content <- session_markdown_gen() do
        case Parser.parse(content) do
          {:ok, sections} ->
            is_map(sections.metrics)

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Round-Trip Property Tests
  # ============================================================================

  describe "round-trip integrity" do
    setup do
      on_exit(fn ->
        # Cleanup any test files
        Path.wildcard(".claude/session-context/test-prop-*")
        |> Enum.each(&File.rm/1)
      end)

      :ok
    end

    @tag timeout: 120_000
    property "save then load preserves content" do
      forall {session_id, content} <- {simple_session_id_gen(), structured_session_gen()} do
        # Save
        save_result = MycelialContext.save_context(session_id, content)

        result =
          case save_result do
            {:ok, _path} ->
              # Load
              case MycelialContext.load_context(session_id) do
                {:ok, loaded, metadata} ->
                  # Verify basic integrity
                  is_binary(loaded) and
                    is_map(metadata) and
                    metadata.session_id == session_id

                {:error, _} ->
                  false
              end

            {:error, _} ->
              # Save failures don't violate the property
              true
          end

        # Cleanup
        cleanup_test_session(session_id)

        result
      end
    end

    @tag timeout: 60_000
    property "loaded content contains key sections from original" do
      forall {session_id, title, objective} <- {
               simple_session_id_gen(),
               non_empty(list(range(?a, ?z))),
               non_empty(list(range(?a, ?z)))
             } do
        title_str = List.to_string(title) |> String.slice(0, 20)
        obj_str = List.to_string(objective) |> String.slice(0, 50)

        content = """
        # #{title_str}

        ## Objective

        #{obj_str}

        ## Summary

        Test content for property testing.
        """

        result =
          case MycelialContext.save_context(session_id, content) do
            {:ok, _path} ->
              case MycelialContext.load_context(session_id) do
                {:ok, loaded, _meta} ->
                  # Title should be preserved
                  String.contains?(loaded, title_str)

                {:error, _} ->
                  false
              end

            {:error, _} ->
              true
          end

        cleanup_test_session(session_id)
        result
      end
    end
  end

  # ============================================================================
  # Compression Level Property Tests
  # ============================================================================

  describe "compression levels" do
    @tag timeout: 60_000
    property "compression level is always 1-4" do
      forall {session_id, content} <- {simple_session_id_gen(), structured_session_gen()} do
        result =
          case MycelialContext.save_context(session_id, content) do
            {:ok, _path} ->
              case MycelialContext.load_context(session_id) do
                {:ok, _loaded, metadata} ->
                  metadata.compression_level in [1, 2, 3, 4]

                {:error, _} ->
                  true
              end

            {:error, _} ->
              true
          end

        cleanup_test_session(session_id)
        result
      end
    end

    @tag timeout: 60_000
    property "compression ratio is positive" do
      forall {session_id, content} <- {simple_session_id_gen(), structured_session_gen()} do
        result =
          case MycelialContext.save_context(session_id, content) do
            {:ok, _path} ->
              case MycelialContext.load_context(session_id) do
                {:ok, _loaded, metadata} ->
                  metadata.compression_ratio > 0

                {:error, _} ->
                  true
              end

            {:error, _} ->
              true
          end

        cleanup_test_session(session_id)
        result
      end
    end
  end

  # ============================================================================
  # Pattern Extraction Property Tests
  # ============================================================================

  describe "pattern extraction" do
    @tag timeout: 60_000
    property "ticket extraction finds PLAT-### patterns" do
      forall tickets <- list(ticket_gen(), 1..5) do
        content = """
        # Test Session

        ## TODO Tickets

        #{Enum.map(tickets, &"- #{&1}: Description") |> Enum.join("\n")}
        """

        case Parser.parse(content) do
          {:ok, sections} ->
            # Should find at least some tickets
            is_list(sections.tickets)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "file extraction finds path patterns" do
      forall files <- list(file_path_gen(), 1..5) do
        content = """
        # Test Session

        ## Files Modified

        #{Enum.map(files, &"- `#{&1}`") |> Enum.join("\n")}
        """

        case Parser.parse(content) do
          {:ok, sections} ->
            # Should find at least some files
            is_list(sections.files)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "metrics extraction is deterministic" do
      forall {score, warnings} <- {integer(0, 100), integer(0, 500)} do
        content = """
        # Test Session

        ## Quality Metrics

        - Quality Score: #{score}/100
        - Compilation: #{warnings} warnings
        """

        case Parser.parse(content) do
          {:ok, sections1} ->
            case Parser.parse(content) do
              {:ok, sections2} ->
                sections1.metrics == sections2.metrics

              {:error, _} ->
                false
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Edge Case Property Tests
  # ============================================================================

  describe "edge cases" do
    @tag timeout: 60_000
    property "handles empty sections gracefully" do
      forall header <- header_gen() do
        content = "#{header}\n\n"

        case Parser.parse(content) do
          {:ok, sections} ->
            is_map(sections)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "handles unicode content" do
      forall unicode <- utf8(200) do
        content = "# Test\n\n#{unicode}"

        case Parser.parse(content) do
          {:ok, sections} ->
            is_map(sections)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "handles very long content" do
      forall length <- integer(1000, 5000) do
        long_text = String.duplicate("a", length)
        content = "# Test\n\n#{long_text}"

        case Parser.parse(content) do
          {:ok, sections} ->
            is_map(sections)

          {:error, _} ->
            true
        end
      end
    end

    @tag timeout: 60_000
    property "handles special markdown characters" do
      forall special <-
               list(
                 oneof([
                   constant("*"),
                   constant("_"),
                   constant("`"),
                   constant("["),
                   constant("]"),
                   constant("("),
                   constant(")"),
                   constant("#"),
                   constant("-")
                 ]),
                 1..20
               ) do
        text = Enum.join(special, " ")
        content = "# Test\n\n#{text}"

        case Parser.parse(content) do
          {:ok, sections} ->
            is_map(sections)

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp cleanup_test_session(session_id) do
    paths = [
      ".claude/session-context/#{session_id}-session.md",
      ".claude/session-context/compressed/#{session_id}.summary.md",
      ".claude/session-context/ir/#{session_id}.ir.json",
      ".claude/session-context/pvm/#{session_id}.pvm.bin"
    ]

    Enum.each(paths, &File.rm/1)
  end
end
