# frozen_string_literal: true

require_relative 'test_helper'
require 'tempfile'
require 'zlib'

class TestProgress < Minitest::Test
  LDIF = Array.new(5000) { |i| "dn: cn=#{i}\ncn: #{i}\n" }.join("\n")

  def with_file(content)
    Tempfile.create(['test', '.ldif'], binmode: true) do |file|
      file.write(content)
      file.flush
      yield file.path
    end
  end

  def reports(input)
    ratios = []
    LdifParser.new(input, on_progress: ->(ratio) { ratios << ratio }).each { nil }
    ratios
  end

  def test_progress_while_reading
    parser = LdifParser.new(LDIF)
    ratios = parser.each_slice(1000).map { parser.progress }

    assert_equal ratios.sort, ratios
    assert_in_delta 1.0, parser.progress
  end

  def test_on_progress_reports_increasing_ratios_up_to_one
    ratios = reports(LDIF)

    assert_operator ratios.size, :>, 1
    assert_equal ratios.sort.uniq, ratios
    assert_in_delta 1.0, ratios.last
  end

  def test_on_progress_with_a_file
    with_file(LDIF) do |path|
      ratios = []
      LdifParser.open(path, on_progress: ->(ratio) { ratios << ratio }).each { nil }

      assert_in_delta 1.0, ratios.last
    end
  end

  def test_on_progress_with_a_gzip_file
    gzip = StringIO.new(+'')
    Zlib::GzipWriter.wrap(gzip) { |gz| gz.write(LDIF) }
    with_file(gzip.string) do |path|
      ratios = []
      LdifParser.open(path, on_progress: ->(ratio) { ratios << ratio }).each { nil }

      assert_in_delta 1.0, ratios.last
    end
  end

  def test_no_progress_for_a_pipe
    IO.pipe do |reader, writer|
      writer.write("dn: cn=a\ncn: a\n")
      writer.close

      assert_empty reports(reader)
      assert_nil LdifParser.new(reader).progress
    end
  end

  def test_progress_is_reset_on_each_iteration
    parser = LdifParser.new(LDIF, on_progress: ->(_ratio) {})
    parser.each { nil }
    parser.first

    assert_operator parser.progress, :<, 1.0
  end
end
