# frozen_string_literal: true

require_relative 'entry_maker'
require 'base64'

class LdifParser
  class EntriesMaker
    R_DN_START = /^dn::?\s+/i

    class << self
      def parse(input, options = {})
        content = []

        until input.eof? || !(line = input.readline).empty? || line.start_with?('#')
          next
        end

        return unless line

        content << line if line.match?(R_DN_START)

        until input.eof? || (line = input.readline).match?(R_DN_START) || line.start_with?('#')
          content << line
        end

        input.seek(-line.length, IO::SEEK_CUR) if !input.eof? && line

        content.map(&:chomp!)

        EntryMaker.new(content.join("\n"), **options).make
      end
    end
  end
end
