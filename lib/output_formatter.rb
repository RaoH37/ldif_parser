# frozen_string_literal: true

require 'json'

class LdifParser
  # Prints entries as JSON Lines, CSV, dns, or only their count.
  class OutputFormatter
    FORMATS = %w[jsonl csv dn count].freeze

    def initialize(format, io, columns: nil, separator: '|')
      raise ArgumentError, 'csv format needs --only to choose its columns' if format == 'csv' && !columns

      @format = format
      @io = io
      @columns = columns
      @separator = separator
    end

    def start
      @count = 0
      @io.puts(csv_row(@columns)) if @format == 'csv'
    end

    def write(entry)
      @count += 1
      case @format
      when 'jsonl' then @io.puts(JSON.generate(entry.transform_values { |value| text(value) }))
      when 'csv' then @io.puts(csv_row(@columns.map { |column| entry.get(column) }))
      when 'dn' then @io.puts(entry.dn)
      end
    end

    def finish
      @io.puts(@count) if @format == 'count'
    end

    private

    def csv_row(values)
      values.map { |value| csv_field(Array(text(value)).join(@separator)) }.join(',')
    end

    def csv_field(field)
      field.match?(/[",\r\n]/) ? "\"#{field.gsub('"', '""')}\"" : field
    end

    def text(value)
      return value.map { |item| text(item) } if value.is_a?(Array)
      return value unless value.is_a?(String) && value.encoding == Encoding::BINARY

      [value].pack('m0')
    end
  end
end
