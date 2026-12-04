# frozen_string_literal: true

require 'rake/testtask'
require 'rubocop/rake_task'

Rake::TestTask.new(:test) do |task|
  task.libs = %w[lib test]
  task.test_files = FileList['test/test_*.rb'].exclude('test/test_benchmark.rb', 'test/test_helper.rb')
  task.warning = true
end

RuboCop::RakeTask.new

task default: :test
