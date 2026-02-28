#!/usr/bin/env ruby
# Session 8: Proper multi-alias warning classification

require 'set'

puts "=== Session 8: Multi-Alias Warning Classification v2 ==="
puts ""

# Parse warnings file
warnings = File.readlines('/tmp/session8-all-warnings.txt').map do |line|
  parts = line.split('|')
  location_parts = parts[1].strip.split(':')
  {
    alias_name: parts[0].strip,
    file: location_parts[0...-2].join(':'),  # Everything except last 2 parts
    line: location_parts[-2].to_i,
    col: location_parts[-1].to_i
  }
end

puts "Total warnings: #{warnings.size}"

# Group by file:line
by_location = warnings.group_by { |w| "#{w[:file]}:#{w[:line]}" }

puts "Unique locations: #{by_location.size}"
puts ""

pattern_a = []
pattern_b = []

by_location.each do |location, warns|
  file, line = location.split(':')
  line_num = line.to_i

  # Read source line
  source_line = File.readlines(file)[line_num - 1] rescue ""
  source_line = source_line.strip

  # Count total aliases in multi-alias syntax
  if match = source_line.match(/alias\s+[\w\.]+\.\{([^}]+)\}/)
    total_aliases = match[1].split(',').size
  elsif source_line.include?('alias ')
    total_aliases = 1
  else
    total_aliases = 0
  end

  unused_count = warns.size
  unused_names = warns.map { |w| w[:alias_name] }

  entry = {
    location: location,
    file: file,
    line: line_num,
    source: source_line,
    total_aliases: total_aliases,
    unused_count: unused_count,
    unused_names: unused_names
  }

  if unused_count == total_aliases && total_aliases > 0
    pattern_b << entry
  elsif unused_count < total_aliases
    pattern_a << entry
  else
    # Single alias (not multi-alias pattern)
    pattern_b << entry
  end
end

puts "=== Classification Results ==="
puts ""
puts "Pattern A (Partial Removal): #{pattern_a.size} locations"
puts "Pattern B (Full Removal):    #{pattern_b.size} locations"
puts ""

# Write Pattern A report
File.open('/tmp/session8-pattern-a-final.txt', 'w') do |f|
  f.puts "=== Pattern A: Partial Removal Required ==="
  f.puts "Total: #{pattern_a.size} locations"
  f.puts ""

  pattern_a.sort_by { |e| e[:file] }.each do |entry|
    f.puts "Location: #{entry[:location]}"
    f.puts "Source:   #{entry[:source]}"
    f.puts "Unused:   #{entry[:unused_names].join(', ')} (#{entry[:unused_count]}/#{entry[:total_aliases]})"
    f.puts ""
  end
end

# Write Pattern B report
File.open('/tmp/session8-pattern-b-final.txt', 'w') do |f|
  f.puts "=== Pattern B: Full Removal (Delete Entire Line) ==="
  f.puts "Total: #{pattern_b.size} locations"
  f.puts ""

  pattern_b.sort_by { |e| e[:file] }.each do |entry|
    f.puts "Location: #{entry[:location]}"
    f.puts "Source:   #{entry[:source]}"
    f.puts "Unused:   #{entry[:unused_names].join(', ')}"
    f.puts ""
  end
end

# Generate batch execution plan
batch_size = 10

b_batches = pattern_b.each_slice(batch_size).to_a
a_batches = pattern_a.each_slice(batch_size).to_a

File.open('/tmp/session8-execution-plan.txt', 'w') do |f|
  f.puts "=== Session 8 Execution Plan ==="
  f.puts ""
  f.puts "PHASE 1: Pattern B Elimination (#{pattern_b.size} warnings, #{b_batches.size} batches)"
  f.puts ""

  b_batches.each_with_index do |batch, idx|
    files = batch.map { |e| e[:file] }.uniq
    f.puts "Batch B-#{idx + 1}: #{batch.size} deletions across #{files.size} files"
    batch.each do |entry|
      f.puts "  - #{entry[:file]}:#{entry[:line]}"
    end
    f.puts ""
  end

  f.puts ""
  f.puts "PHASE 2: Pattern A Elimination (#{pattern_a.size} warnings, #{a_batches.size} batches)"
  f.puts ""

  a_batches.each_with_index do |batch, idx|
    files = batch.map { |e| e[:file] }.uniq
    f.puts "Batch A-#{idx + 1}: #{batch.size} surgical removals across #{files.size} files"
    batch.each do |entry|
      f.puts "  - #{entry[:file]}:#{entry[:line]} (remove #{entry[:unused_names].join(', ')})"
    end
    f.puts ""
  end

  f.puts ""
  f.puts "Expected Results:"
  f.puts "  - Pattern B: #{pattern_b.size} warnings eliminated"
  f.puts "  - Pattern A: #{pattern_a.size} warnings eliminated"
  f.puts "  - Total:     #{pattern_a.size + pattern_b.size} warnings eliminated"
  f.puts "  - Remaining: 0-5 edge cases for Session 9"
end

puts "Files generated:"
puts "  - /tmp/session8-pattern-a-final.txt (#{pattern_a.size} locations)"
puts "  - /tmp/session8-pattern-b-final.txt (#{pattern_b.size} locations)"
puts "  - /tmp/session8-execution-plan.txt"
puts ""
puts "=== Classification Complete ==="
