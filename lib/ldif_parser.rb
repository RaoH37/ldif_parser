# frozen_string_literal: true

require_relative 'reader'
require_relative 'version'
require 'stringio'

# Streaming LDIF parser built for very large files.
class LdifParser
  include Enumerable

  class ParseError < StandardError; end

  class << self
    def open(path, **)
      input = File.open(File.expand_path(path))
      parser = new(input, **)
      return parser.tap { ObjectSpace.define_finalizer(parser, finalizer(input)) } unless block_given?

      begin
        yield parser
      ensure
        parser.close
      end
      parser
    end

    private

    def finalizer(io)
      proc { io.close }
    end
  end

  attr_reader :input

  def initialize(what, **)
    @input = if what.is_a?(String)
               StringIO.new(what)
             elsif what.respond_to?(:each_line)
               what
             else
               raise ArgumentError, 'expected an LDIF String or an IO'
             end

    @reader = Reader.new(@input, **)
  end

  def close
    @input.close
  end

  def lock
    @input.flock File::LOCK_SH if @input.respond_to? :flock

    return unless block_given?

    begin
      yield self
    ensure
      unlock
    end
  end

  def unlock
    return unless @input.respond_to? :flock

    @input.flock File::LOCK_UN
  end

  def each(&)
    return enum_for(:each) unless block_given?

    rewind
    lock { @reader.each(&) }
    self
  end

  private

  def rewind
    @input.rewind
  rescue Errno::ESPIPE
    nil
  end
end
