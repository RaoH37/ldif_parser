# frozen_string_literal: true

require 'stringio'
require 'zlib'

class LdifParser
  # Reads a gzip file, multi-member ones included, as a stream of lines.
  # Zlib::GzipReader#each_line is slow: the file is inflated in large chunks, split into lines by StringIO#each_line.
  class GzipInput
    MAGIC = "\x1F\x8B".b
    CHUNK_SIZE = 1 << 16
    NEWLINE = "\n".b

    def self.gzip?(file)
      magic = file.read(2)
      file.rewind
      magic == MAGIC
    end

    def initialize(file)
      @file = file
    end

    def each_line(chomp: false, &)
      rest = nil
      each_chunk do |chunk|
        chunk.prepend(rest) if rest
        rest = split_lines(chunk, chomp, &)
      end
      yield line(rest, chomp) if rest && !rest.empty?
      self
    end

    def rewind
      @file.rewind
    end

    def pos
      @file.pos
    end

    def size
      @file.size
    end

    def flock(...)
      @file.flock(...)
    end

    def close
      @file.close
    end

    def closed?
      @file.closed?
    end

    private

    def split_lines(chunk, chomp, &)
      last = chunk.byterindex(NEWLINE)
      return chunk unless last

      rest = chunk.byteslice(last + 1, chunk.bytesize - last - 1)
      chunk.bytesplice(last + 1, rest.bytesize, '')
      StringIO.new(chunk.force_encoding(Encoding.default_external)).each_line(chomp:, &)
      rest
    end

    def line(rest, chomp)
      rest.force_encoding(Encoding.default_external)
      chomp ? rest.chomp : rest
    end

    def each_chunk(&)
      @file.rewind
      loop do
        gzip = Zlib::GzipReader.new(@file)
        read_chunks(gzip, &)
        unused = gzip.unused
        gzip.finish
        break unless unused

        @file.pos -= unused.bytesize
      end
    end

    def read_chunks(gzip)
      loop { yield gzip.readpartial(CHUNK_SIZE).force_encoding(Encoding::BINARY) }
    rescue EOFError
      nil
    end
  end
end
