require "coverage"

Coverage.start(lines: true, branches: true)

at_exit do
  root = File.expand_path("../..", __dir__)
  files = Dir.glob(File.join(root, "app/**/*.rb")).sort
  results = Coverage.result
  missing = files - results.keys
  abort "Coverage did not load: #{missing.map { |file| file.delete_prefix("#{root}/") }.join(", ")}" if missing.any?

  total_lines = covered_lines = total_branches = covered_branches = 0

  puts "\nApplication Ruby coverage"
  files.each do |file|
    result = results.fetch(file)
    lines = result.fetch(:lines).compact
    branches = result.fetch(:branches).values.flat_map(&:values)
    hit_lines = lines.count(&:positive?)
    hit_branches = branches.count(&:positive?)
    covered_lines += hit_lines
    total_lines += lines.size
    covered_branches += hit_branches
    total_branches += branches.size
    puts "#{file.delete_prefix("#{root}/")}: #{hit_lines}/#{lines.size} lines, #{hit_branches}/#{branches.size} branches"

    missed = result.fetch(:lines).each_index.select { |index| result.fetch(:lines)[index] == 0 }
    puts "  Uncovered lines: #{missed.map { |index| index + 1 }.join(', ')}" if missed.any?
  end

  printf "Line coverage: %d/%d (%.2f%%)\n", covered_lines, total_lines, 100.0 * covered_lines / total_lines
  printf "Branch coverage: %d/%d (%.2f%%)\n", covered_branches, total_branches, 100.0 * covered_branches / total_branches
end
