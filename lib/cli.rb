# frozen_string_literal: true

require 'optparse'
require_relative 'ldif_parser'
require_relative 'output_formatter'
require_relative 'progress_bar'

class LdifParser
  # Command line interface: filters LDIF files and prints their entries.
  class CLI
    FORMATS = OutputFormatter::FORMATS
    SCOPES = %w[sub one base].freeze

    def initialize(stdout: $stdout, stderr: $stderr, stdin: $stdin)
      @stdout = stdout
      @stderr = stderr
      @stdin = stdin
      @format = 'jsonl'
      @separator = '|'
      @options = {}
    end

    def run(argv)
      paths = option_parser.parse(argv)
      formatter = build_formatter
      (paths.empty? ? ['-'] : paths).each { |path| process(path, formatter) }
      0
    rescue Errno::EPIPE
      0
    rescue OptionParser::ParseError, ArgumentError => e
      fail_with("#{e.message}\n#{option_parser.banner}")
    rescue ParseError, SystemCallError, Zlib::Error => e
      fail_with(e.message)
    end

    private

    def option_parser
      @option_parser ||= OptionParser.new do |opts|
        opts.banner = 'Usage: ldif_parser [options] [FILE...]  (reads stdin without FILE or with -)'
        filter_options(opts)
        output_options(opts)
        opts.on('-v', '--version', 'Print the version') { exit_with_version }
      end
    end

    def filter_options(opts)
      section(opts, 'Filters:')
      opts.on('-o', '--only ATTRS', Array, 'Keep only these attributes') { |list| @options[:only] = list }
      opts.on('-e', '--except ATTRS', Array, 'Drop these attributes') { |list| @options[:except] = list }
      opts.on('-c', '--object-class CLASSES', Array, 'Keep entries having one of these object classes') do |list|
        @options[:object_classes] = list
      end
      opts.on('-b', '--base DN', 'Keep entries under this DN') { |dn| @options[:base] = dn }
      opts.on('-s', '--scope SCOPE', SCOPES, "Scope under --base: #{SCOPES.join(', ')} (default: sub)") do |scope|
        @options[:scope] = scope.to_sym
      end
    end

    def output_options(opts)
      section(opts, 'Output:')
      opts.on('-f', '--format FORMAT', FORMATS, "#{FORMATS.join(', ')} (default: jsonl)") { |f| @format = f }
      opts.on('-m', '--minimized', 'jsonl: a single value is printed without its array') { @options[:minimized] = true }
      opts.on('-d', '--downcase', 'Downcase attribute names') { @options[:keys] = :downcase }
      opts.on('--separator SEP', 'csv: separator between the values of an attribute (default: |)') do |sep|
        @separator = sep
      end
      opts.on('-p', '--progress', 'Draw a progress bar on stderr') { @progress = true }
    end

    def build_formatter
      columns = @options[:only] && ['dn', *@options[:only]]
      OutputFormatter.new(@format, @stdout, columns:, separator: @separator)
    end

    def section(opts, title)
      opts.separator ''
      opts.separator title
    end

    def process(path, formatter)
      bar = ProgressBar.new(@stderr, label: File.basename(path)) if @progress && path != '-'
      parser = open_parser(path, bar)
      formatter.start
      parser.each { |entry| formatter.write(entry) }
      formatter.finish
    ensure
      bar&.finish
      parser&.close unless path == '-'
    end

    def open_parser(path, bar)
      options = @options.dup
      options[:on_progress] = bar.method(:update) if bar
      return LdifParser.new(@stdin, **options) if path == '-'

      LdifParser.open(path, **options)
    end

    def fail_with(message)
      @stderr.puts("ldif_parser: #{message}")
      1
    end

    def exit_with_version
      @stdout.puts(LdifParser.version)
      exit
    end
  end
end
