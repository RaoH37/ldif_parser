# frozen_string_literal: true

require_relative 'test_helper'
require 'tempfile'
require 'zlib'

class TestGzipInput < Minitest::Test
  def gzip(str)
    io = StringIO.new(+'')
    Zlib::GzipWriter.wrap(io) { |gz| gz.write(str) }
    io.string
  end

  def with_file(content)
    Tempfile.create(['test', '.ldif.gz'], binmode: true) do |file|
      file.write(content)
      file.flush
      yield file.path
    end
  end

  def test_reads_gzip_file
    with_file(gzip(LDIF_ENTRY_STR)) do |path|
      assert_equal LdifParser.new(LDIF_ENTRY_STR).to_a, LdifParser.open(path).to_a
    end
  end

  def test_detects_gzip_by_content_not_extension
    with_file(LDIF_ENTRY_STR) do |path|
      assert_equal 1, LdifParser.open(path).count
    end
  end

  def test_reads_multi_member_gzip_file
    with_file(gzip("dn: cn=a\ncn: a\n\n") + gzip("dn: cn=b\ncn: b\n")) do |path|
      assert_equal %w[cn=a cn=b], LdifParser.open(path).map(&:dn)
    end
  end

  def test_lines_across_chunks
    ldif = Array.new(3000) { |i| "dn: cn=é#{i}\ndescription: #{'x' * 500}\n" }.join("\n")
    with_file(gzip(ldif)) do |path|
      entries = LdifParser.open(path).map { |entry| [entry.dn, entry[:description].first.size] }

      assert_equal Array.new(3000) { |i| ["cn=é#{i}", 500] }, entries
    end
  end

  def test_last_line_without_newline
    with_file(gzip("dn: cn=a\r\ncn: a")) do |path|
      assert_equal [{ dn: 'cn=a', cn: ['a'] }], LdifParser.open(path).to_a
    end
  end

  def test_can_iterate_twice
    with_file(gzip(LDIF_ENTRY_STR)) do |path|
      LdifParser.open(path) do |parser|
        assert_equal parser.to_a, parser.to_a
      end
    end
  end

  def test_stops_early
    with_file(gzip(Array.new(100) { |i| "dn: cn=#{i}\n" }.join("\n"))) do |path|
      assert_equal %w[cn=0 cn=1], LdifParser.open(path).first(2).map(&:dn)
    end
  end
end
