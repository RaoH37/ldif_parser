# frozen_string_literal: true

require_relative 'attribute_keys'
require_relative 'entry_builder'
require_relative 'entry_selector'
require_relative 'progress'

class LdifParser
  # Streams LDIF records from an IO, one Entry per record, in a single pass.
  class Reader
    COLON = ':'.ord
    SPACE = ' '.ord
    HASH = '#'.ord
    DN = AttributeKeys::DN
    DN_LINE = /\Adn:/i

    ATTRIBUTE_OPTIONS = %i[only except keys].freeze

    def initialize(input, progress: Progress.new(input), minimized: false, **options)
      @input = input
      @progress = progress
      selector = EntrySelector.new(**options.except(*ATTRIBUTE_OPTIONS))
      @attributes = AttributeKeys.new(**options.slice(*ATTRIBUTE_OPTIONS), object_classes: selector.object_classes?)
      @builder = EntryBuilder.new(selector, minimized:)
    end

    def each
      reset
      @input.each_line(chomp: true) do |line|
        @lineno += 1
        entry = read_line(line)
        yield entry if entry
      end
      entry = finish_entry
      yield entry if entry
      @progress.finish
    end

    private

    def reset
      @lineno = 0
      @attribute = nil
      @value = nil
      @base64 = false
      @builder.reset
      @progress.reset
    end

    def read_line(line)
      case line.getbyte(0)
      when nil then finish_entry
      when SPACE then continue_value(line)
      when HASH then skip_line
      else read_attribute(line) unless @builder.skipping? && !line.match?(DN_LINE)
      end
    end

    def skip_line
      store_value
      @attribute = false
      nil
    end

    def continue_value(line)
      if @attribute
        @value << line.byteslice(1..)
      elsif @attribute.nil?
        parse_error('unexpected continuation line')
      end
      nil
    end

    def read_attribute(line)
      store_value
      colon = line.byteindex(':') || parse_error('missing ":" separator')
      name = line.byteslice(0, colon)
      attribute = @attributes[name]
      finished = attribute.equal?(DN) ? @builder.start : nil
      return skip_outside_entry(name) unless @builder.open?
      return skip_line if @builder.reject?(attribute)

      @attribute = attribute
      read_value(line, colon) if attribute
      finished
    end

    def read_value(line, colon)
      @base64 = line.getbyte(colon + 1) == COLON
      start = @base64 ? colon + 2 : colon + 1
      @value = line.byteslice(start, line.bytesize - start)
      @value.lstrip!
    end

    def skip_outside_entry(name)
      return skip_line if @builder.skipping?

      parse_error("attribute \"#{name}\" outside of an entry") unless name.casecmp?('version')
      skip_line
    end

    def store_value
      attribute = @attribute
      @attribute = nil
      @builder.add(attribute, @base64 ? decode(@value) : @value) if attribute
    end

    def decode(value)
      decoded = value.unpack1('m')
      decoded.force_encoding(Encoding::UTF_8)
      decoded.valid_encoding? ? decoded : decoded.force_encoding(Encoding::BINARY)
    end

    def finish_entry
      store_value
      @attribute = nil
      @progress.tick
      @builder.finish
    end

    def parse_error(message)
      raise ParseError, "line #{@lineno}: #{message}"
    end
  end
end
