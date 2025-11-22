#!/usr/bin/env ruby
# Session 8: Simple direct unused alias elimination
# Reads from compiler output and deletes specified alias lines

require 'open3'
require 'fileutils'

def get_unused_alias_locations
  # Run compilation and extract warnings
  stdout, stderr, status = Open3.capture3("mix", "compile", "--force")
  output = stdout + stderr

  # Parse warnings
  locations = []
  current_file = nil
  current_alias = nil

  output.split("\n").each do |line|
    # Match file location lines like: "└─ (app) lib/file.ex:line:col: Module"
    if match = line.match(/└─.*?\s+(lib\/[^:]+):(\d+):(\d+):/)
      if current_alias
        locations << {
          file: match[1],
          line: match[2].to_i,
          col: match[3].to_i,
          alias_name: current_alias
        }
        current_alias = nil
      end
    # Match warning lines like: "warning: unused alias AliasName"
    elsif match = line.match(/warning:\s+unused alias\s+(\w+)/)
      current_alias = match[1]
    end
  end

  locations
end

def group_by_location(locations)
  # Group warnings by file:line
  by_location = {}
  locations.each do |loc|
    key = "#{loc[:file]}:#{loc[:line]}"
    by_location[key] ||= []
    by_location[key] << loc[:alias_name]
  end
  by_location
end

def eliminate_batch(batch_num, dry_run: false)
  puts "=== Session 8: Batch #{batch_num} Elimination ==="
  puts "Mode: #{dry_run ? 'DRY RUN' : 'LIVE'}"
  puts ""

  # Get all warnings
  locations = get_unused_alias_locations
  by_location = group_by_location(locations)

  puts "Total locations with unused aliases: #{by_location.size}"

  # Convert to sorted array for consistent batching
  sorted_locations = by_location.keys.sort

  # Calculate batch range
  batch_size = 10
  start_idx = (batch_num - 1) * batch_size
  end_idx = start_idx + batch_size - 1

  batch_locations = sorted_locations[start_idx..end_idx] || []

  if batch_locations.empty?
    puts "❌ Batch #{batch_num} is empty"
    return false
  end

  puts "Batch #{batch_num}: #{batch_locations.size} locations"
  puts ""

  # Group by file
  by_file = {}
  batch_locations.each do |loc_key|
    file, line = loc_key.split(':')
    by_file[file] ||= []
    by_file[file] << line.to_i
  end

  # Process each file
  by_file.each do |file, lines_to_delete|
    puts "📝 #{file}"

    # Read file
    file_lines = File.readlines(file)

    # Sort lines in reverse order to delete from bottom up
    lines_to_delete.sort.reverse.each do |line_num|
      line_idx = line_num - 1
      line_content = file_lines[line_idx].rstrip

      puts "  Line #{line_num}: #{line_content}"

      unless dry_run
        file_lines.delete_at(line_idx)
      end
    end

    unless dry_run
      File.write(file, file_lines.join)
      puts "  ✅ Updated"
    end

    puts ""
  end

  if dry_run
    puts "=== DRY RUN COMPLETE ==="
    puts "Run without --dry-run to apply changes"
  else
    puts "=== Batch #{batch_num} Complete ==="
    puts ""
    puts "Next steps:"
    puts "1. Verify compilation: mix compile"
    puts "2. Run tests: mix test"
    puts "3. Commit if successful"
    puts "4. Continue with batch #{batch_num + 1}"
  end

  true
end

# Main execution
if ARGV.empty?
  puts "Usage: #{$0} <batch_number> [--dry-run]"
  puts ""
  puts "Example: #{$0} 1 --dry-run"
  puts "         #{$0} 1"
  exit 1
end

batch_num = ARGV[0].to_i
dry_run = ARGV.include?('--dry-run')

eliminate_batch(batch_num, dry_run: dry_run)
