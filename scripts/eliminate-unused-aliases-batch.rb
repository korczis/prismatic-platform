#!/usr/bin/env ruby
# Session 8: Automated unused alias elimination

require 'fileutils'

puts "=== Session 8: Batch Unused Alias Elimination ==="
puts ""

# Check if batch number is provided
if ARGV.empty?
  puts "Usage: #{$0} <batch_number> [--dry-run]"
  puts ""
  puts "Available batches: 1-7 (10 deletions each)"
  puts "Use --dry-run to preview changes without modifying files"
  exit 1
end

batch_num = ARGV[0].to_i
dry_run = ARGV.include?('--dry-run')

if batch_num < 1 || batch_num > 7
  puts "❌ Invalid batch number. Must be 1-7"
  exit 1
end

# Read the warnings file
warnings = File.readlines('/tmp/session8-all-warnings.txt').map do |line|
  parts = line.split('|')
  location_parts = parts[1].strip.split(':')
  {
    alias_name: parts[0].strip,
    file: location_parts[0...-2].join(':'),
    line: location_parts[-2].to_i,
    col: location_parts[-1].to_i
  }
end

# Group by location to handle multi-alias patterns
by_location = warnings.group_by { |w| "#{w[:file]}:#{w[:line]}" }

# Convert to array and sort for consistent batching
locations = by_location.keys.sort

# Calculate batch range
batch_size = 10
start_idx = (batch_num - 1) * batch_size
end_idx = start_idx + batch_size - 1

batch_locations = locations[start_idx..end_idx] || []

if batch_locations.empty?
  puts "❌ Batch #{batch_num} is empty (no more warnings)"
  exit 1
end

puts "Batch #{batch_num}: Processing #{batch_locations.size} locations"
puts "Mode: #{dry_run ? 'DRY RUN (preview only)' : 'LIVE (will modify files)'}"
puts ""

# Group locations by file for efficient processing
by_file = batch_locations.group_by { |loc| loc.split(':')[0] }

modifications = {}

by_file.each do |file, locations|
  puts "File: #{file}"

  # Read file content
  lines = File.readlines(file)

  # Collect line numbers to delete (convert to 0-based index)
  lines_to_delete = locations.map { |loc| loc.split(':')[1].to_i - 1 }.sort.reverse

  lines_to_delete.each do |line_idx|
    line_content = lines[line_idx].rstrip
    puts "  Line #{line_idx + 1}: #{line_content}"

    if dry_run
      puts "    [DRY RUN] Would delete this line"
    else
      # Mark line for deletion
      lines[line_idx] = nil
    end
  end

  unless dry_run
    # Remove nil entries and write back
    new_content = lines.compact.join
    modifications[file] = new_content
  end

  puts ""
end

if dry_run
  puts "=== DRY RUN COMPLETE ==="
  puts ""
  puts "#{batch_locations.size} lines would be deleted from #{by_file.size} files"
  puts "Run without --dry-run to apply changes"
else
  # Write modifications
  modifications.each do |file, content|
    File.write(file, content)
    puts "✅ Updated: #{file}"
  end

  puts ""
  puts "=== Batch #{batch_num} Complete ==="
  puts ""
  puts "#{batch_locations.size} alias lines deleted from #{by_file.size} files"
  puts ""
  puts "Next steps:"
  puts "1. Run: mix compile 2>&1 | grep 'warning.*unused alias' | wc -l"
  puts "2. Verify remaining warnings"
  puts "3. Run tests: mix test"
  puts "4. If all pass, commit changes"
  puts "5. Continue with batch #{batch_num + 1}"
end
