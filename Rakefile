# frozen_string_literal: true

require 'rake/testtask'

Rake::TestTask.new(:test) do |task|
  task.libs = %w[lib test]
  task.test_files = FileList['test/test_*.rb'].exclude('test/test_benchmark.rb', 'test/test_helper.rb')
  task.warning = true
end

task default: :test
