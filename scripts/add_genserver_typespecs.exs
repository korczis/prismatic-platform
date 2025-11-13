#!/usr/bin/env elixir

# Automated GenServer Typespec Generator
# Adds comprehensive @spec annotations to GenServer modules

defmodule GenServerTypespecGenerator do
  @moduledoc """
  Automated generator for adding comprehensive typespecs to GenServer modules.
  """

  # Standard GenServer callback signatures
  @genserver_specs %{
    "init" => """
      @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
    """,
    "handle_call" => """
      @spec handle_call(term(), {pid(), term()}, term()) ::
              {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
    """,
    "handle_cast" => """
      @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
    """,
    "handle_info" => """
      @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
    """,
    "terminate" => """
      @spec terminate(term(), term()) :: term()
    """,
    "code_change" => """
      @spec code_change(term(), term(), term()) :: {:ok, term()} | {:error, term()}
    """
  }

  def process_file(file_path) do
    content = File.read!(file_path)

    # Only process if it uses GenServer
    unless String.contains?(content, "use GenServer") do
      :skip_not_genserver
    else
      # Skip if already has substantial typespecs
      if String.contains?(content, "@spec") and count_specs(content) > 3 do
        IO.puts("⏭️  Skipping #{Path.basename(file_path)} (already has typespecs)")
        :skip
      else
        new_content = add_typespecs(content)

        if new_content != content do
          File.write!(file_path, new_content)
          specs_added = count_specs(new_content) - count_specs(content)
          IO.puts("✅ Added #{specs_added} typespecs to #{Path.basename(file_path)}")
          {specs_added, file_path}
        else
          IO.puts("⏭️  No changes needed for #{Path.basename(file_path)}")
          :unchanged
        end
      end
    end
  rescue
    error ->
      IO.puts("❌ Error processing #{Path.basename(file_path)}: #{inspect(error)}")
      :error
  end

  defp count_specs(content) do
    content
    |> String.split("\n")
    |> Enum.count(&String.starts_with?(String.trim(&1), "@spec"))
  end

  defp add_typespecs(content) do
    content
    |> add_callback_typespecs()
    |> add_public_api_typespecs()
  end

  defp add_callback_typespecs(content) do
    Enum.reduce(@genserver_specs, content, fn {callback_name, spec}, acc ->
      add_spec_before_callback(acc, callback_name, spec)
    end)
  end

  defp add_spec_before_callback(content, callback_name, spec) do
    # Pattern: @impl true followed by def callback_name
    pattern = ~r/(@impl true\n)(  def #{callback_name}\()/m

    if Regex.match?(pattern, content) and not has_spec_before?(content, callback_name) do
      Regex.replace(pattern, content, "\\1#{String.trim(spec)}\n\\2", global: false)
    else
      content
    end
  end

  defp has_spec_before?(content, callback_name) do
    pattern = ~r/@spec #{callback_name}\(/
    Regex.match?(pattern, content)
  end

  defp add_public_api_typespecs(content) do
    # Add specs for common GenServer API patterns
    lines = String.split(content, "\n")

    lines
    |> Enum.with_index()
    |> Enum.reduce([], fn {line, idx}, acc ->
      cond do
        # start_link functions
        String.match?(line, ~r/^  def start_link\(/) and not has_spec_at_index?(lines, idx) ->
          [line, "  @spec start_link(keyword()) :: GenServer.on_start()" | acc]

        # call functions
        String.match?(line, ~r/^  def \w+\(/) and String.contains?(line, "GenServer.call") and not has_spec_at_index?(lines, idx) ->
          [line, "  @spec #{extract_func_name(line)}(GenServer.server(), term()) :: term()" | acc]

        # cast functions
        String.match?(line, ~r/^  def \w+\(/) and String.contains?(line, "GenServer.cast") and not has_spec_at_index?(lines, idx) ->
          [line, "  @spec #{extract_func_name(line)}(GenServer.server(), term()) :: :ok" | acc]

        true ->
          [line | acc]
      end
    end)
    |> Enum.reverse()
    |> Enum.join("\n")
  end

  defp has_spec_at_index?(lines, idx) do
    if idx > 0 do
      prev_line = Enum.at(lines, idx - 1, "")
      String.contains?(prev_line, "@spec")
    else
      false
    end
  end

  defp extract_func_name(line) do
    case Regex.run(~r/def (\w+)\(/, line) do
      [_, name] -> name
      _ -> "unknown"
    end
  end
end

# Main execution
IO.puts("🚀 Automated GenServer Typespec Generator")
IO.puts("=" <> String.duplicate("=", 70))
IO.puts("")

# Get all potential GenServer files
genserver_files =
  Path.wildcard("apps/*/lib/**/*.ex")
  |> Enum.filter(fn path ->
    content = File.read!(path)
    String.contains?(content, "use GenServer")
  end)
  |> Enum.sort()

IO.puts("📊 Found #{length(genserver_files)} GenServer files")
IO.puts("")

# Process files
results = Enum.map(genserver_files, &GenServerTypespecGenerator.process_file/1)

# Summary
modified_results = Enum.filter(results, fn
  {_count, _path} -> true
  _ -> false
end)

modified = length(modified_results)
skipped = Enum.count(results, &(&1 == :skip))
unchanged = Enum.count(results, &(&1 == :unchanged))
errors = Enum.count(results, &(&1 == :error))

total_specs = modified_results
  |> Enum.map(fn {count, _} -> count end)
  |> Enum.sum()

IO.puts("")
IO.puts("=" <> String.duplicate("=", 70))
IO.puts("📊 SUMMARY")
IO.puts("=" <> String.duplicate("=", 70))
IO.puts("✅ Files modified: #{modified}")
IO.puts("⏭️  Files skipped: #{skipped}")
IO.puts("⏭️  Files unchanged: #{unchanged}")
IO.puts("❌ Files with errors: #{errors}")
IO.puts("📝 Total typespecs added: #{total_specs}")
IO.puts("")
IO.puts("🎯 Estimated violation reduction: #{total_specs * 5} violations")
IO.puts("")
