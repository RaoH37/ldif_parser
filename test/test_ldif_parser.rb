# frozen_string_literal: true

require_relative 'test_helper'
require 'tempfile'

class TestLdifParser < Minitest::Test
  def test_has_version_number
    refute_nil LdifParser.gem_version
  end

  def test_stringio_from_str
    parser = LdifParser.new(LDIF_ENTRY_STR)
    assert_kind_of StringIO, parser.input
  end

  def test_accepts_io
    parser = LdifParser.new(StringIO.new(LDIF_ENTRY_STR))
    assert_equal 1, parser.count
  end

  def test_rejects_unknown_input
    assert_raises(ArgumentError) { LdifParser.new(42) }
  end

  def test_each_without_block_returns_enumerator
    enum = LdifParser.new(LDIF_ENTRY_STR).each
    assert_kind_of Enumerator, enum
    assert_equal 'uid=maxime,ou=people,dc=desecot,dc=fr', enum.first.dn
  end

  def test_can_iterate_twice
    parser = LdifParser.new(LDIF_ENTRY_STR)
    assert_equal parser.to_a, parser.to_a
  end

  def test_reads_from_pipe
    IO.pipe do |reader, writer|
      writer.write(LDIF_ENTRY_STR)
      writer.close
      assert_equal 1, LdifParser.new(reader).count
    end
  end

  def test_open_with_block_closes_file_on_error
    with_ldif_file do |path|
      parser = nil
      assert_raises(RuntimeError) do
        LdifParser.open(path) do |p|
          parser = p
          raise 'boom'
        end
      end
      assert parser.input.closed?
    end
  end

  def test_open_with_options
    with_ldif_file do |path|
      assert_equal %i[dn mail], LdifParser.open(path, only: %w[mail]).first.keys
    end
  end

  private

  def with_ldif_file
    Tempfile.create(['test', '.ldif']) do |file|
      file.write(LDIF_ENTRY_STR)
      file.flush
      yield file.path
    end
  end
end
