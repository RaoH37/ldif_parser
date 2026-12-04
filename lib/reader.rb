# frozen_string_literal: true

require_relative 'attribute_keys'
require_relative 'entry'

class LdifParser
  # Streams LDIF records from an IO, one Entry per record, in a single pass.
  class Reader
    COLON = ':'.ord
    SPACE = ' '.ord
    HASH = '#'.ord

    def initialize(input, minimized: false, only: [], except: [])
      @input = input
      @minimized = minimized
      @keys = AttributeKeys.new(only:, except:)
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
    end

    private

    def reset
      @lineno = 0
      @entry = nil
      @key = nil
      @value = nil
      @base64 = false
    end

    def read_line(line)
      case line.getbyte(0)
      when nil then finish_entry
      when SPACE then continue_value(line)
      when HASH then skip_comment
      else read_attribute(line)
      end
    end

    def skip_comment
      store_value
      @key = false
      nil
    end

    def continue_value(line)
      if @key
        @value << line.byteslice(1..)
      elsif @key.nil?
        parse_error('unexpected continuation line')
      end
      nil
    end

    def read_attribute(line)
      store_value
      colon = line.byteindex(':') || parse_error('missing ":" separator')
      name = line.byteslice(0, colon)
      key = @keys[name]
      finished = key == :dn ? start_entry : nil
      return skip_outside_entry(name) unless @entry

      @key = key
      read_value(line, colon) if key
      finished
    end

    def read_value(line, colon)
      @base64 = line.getbyte(colon + 1) == COLON
      start = @base64 ? colon + 2 : colon + 1
      @value = line.byteslice(start, line.bytesize - start)
      @value.lstrip!
    end

    def skip_outside_entry(name)
      parse_error("attribute \"#{name}\" outside of an entry") unless name.casecmp?('version')
      @key = false
      nil
    end

    def start_entry
      previous = finish_entry
      @entry = Entry.new
      previous
    end

    def store_value
      return @key = nil unless @key

      value = @base64 ? decode(@value) : @value
      if @key == :dn
        @entry[:dn] = value
      else
        (@entry[@key] ||= []) << value
      end
      @key = nil
    end

    def decode(value)
      decoded = value.unpack1('m')
      decoded.force_encoding(Encoding::UTF_8)
      decoded.valid_encoding? ? decoded : decoded.force_encoding(Encoding::BINARY)
    end

    def finish_entry
      store_value
      entry = @entry
      @entry = nil
      entry&.minimize! if @minimized
      entry
    end

    def parse_error(message)
      raise ParseError, "line #{@lineno}: #{message}"
    end
  end
end
