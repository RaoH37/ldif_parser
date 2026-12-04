# frozen_string_literal: true

require_relative 'test_helper'

class TestReader < Minitest::Test
  def parse(str, **)
    LdifParser.new(str, **).to_a
  end

  def entry
    parse(LDIF_ENTRY_STR).first
  end

  def test_is_an_entry
    assert_instance_of LdifParser::Entry, entry
  end

  def test_multi_valued_attributes_are_arrays
    assert_equal %w[maxime.desecot@gmail.com desecot.maxime@gmail.com], entry[:mail]
    assert_equal ['maxime'], entry[:givenName]
  end

  def test_base64_value
    assert_equal ['désécot'], entry[:sn]
    assert_equal ['maxime désécot'], entry[:displayName]
  end

  def test_binary_base64_value
    value = parse("dn: cn=a\njpegPhoto:: /9j/4A==\n").first[:jpegPhoto].first

    assert_equal Encoding::BINARY, value.encoding
    assert_equal "\xFF\xD8\xFF\xE0".b, value
  end

  def test_folded_line
    assert_equal 205, entry[:userApiKey].first.length
  end

  def test_folded_line_keeps_inner_spaces
    assert_equal ['hello world'], parse("dn: cn=a\ndescription: hello\n  world\n").first[:description]
  end

  def test_folded_dn
    assert_equal 'cn=a,dc=example', parse("dn: cn=a,\n dc=example\ncn: a\n").first.dn
  end

  def test_dn_is_a_string
    assert_equal 'uid=maxime,ou=people,dc=desecot,dc=fr', entry.dn
  end

  def test_empty_dn
    assert_equal '', parse("dn:\nobjectClass: top\n").first.dn
  end

  def test_dn_without_space
    entries = parse("dn: cn=a\ncn: a\n\ndn:cn=b\ncn: b\n")

    assert_equal %w[cn=a cn=b], entries.map(&:dn)
  end

  def test_base64_dn
    assert_equal 'cn=é', parse("dn:: Y249w6k=\ncn: a\n").first.dn
  end

  def test_utf8_dn
    entries = parse("dn: cn=é\ncn: a\n\ndn: cn=éé\ncn: b\n\ndn: cn=c\ncn: c\n")

    assert_equal %w[cn=é cn=éé cn=c], entries.map(&:dn)
  end

  def test_entries_without_blank_line
    assert_equal %w[cn=a cn=b], parse("dn: cn=a\ncn: a\ndn: cn=b\ncn: b\n").map(&:dn)
  end

  def test_version_and_leading_blank_lines_are_skipped
    entries = parse("\n\nversion: 1\n\n\ndn: cn=a\ncn: a\n")

    assert_equal ['cn=a'], entries.map(&:dn)
  end

  def test_comments_are_skipped
    entries = parse("# head\n# folded\n comment\ndn: cn=a\n# inside\ncn: a\n\ndn: cn=b\ncn: b\n")

    assert_equal [{ dn: 'cn=a', cn: ['a'] }, { dn: 'cn=b', cn: ['b'] }], entries
  end

  def test_crlf_line_endings
    assert_equal [{ dn: 'cn=a', cn: ['a'] }], parse("dn: cn=a\r\ncn: a\r\n\r\n")
  end

  def test_attribute_names_with_hyphens_and_options
    entry = parse("dn: cn=a\nx-custom: v\ncn;lang-fr: w\n").first

    assert_equal ['v'], entry[:'x-custom']
    assert_equal ['w'], entry[:'cn;lang-fr']
  end

  def test_insensitive_key
    assert_equal entry[:uuid], entry.get('UUID')
    assert_equal entry[:givenName], entry.get('givenname')
    assert_equal entry[:givenName], entry.get(:GIVENNAME)
  end

  def test_get_missing_key
    assert_nil entry.get('missing')
  end

  def test_minimized
    entry = parse(LDIF_ENTRY_STR, minimized: true).first

    assert_equal 'uid=maxime,ou=people,dc=desecot,dc=fr', entry.dn
    assert_equal 'maxime', entry[:uid]
    assert_kind_of Array, entry[:mail]
  end

  def test_only_keeps_dn
    entry = parse(LDIF_ENTRY_STR, only: %w[MAIL sn]).first

    assert_equal %i[dn sn mail], entry.keys
  end

  def test_except
    entry = parse(LDIF_ENTRY_STR, except: %w[userApiKey mail]).first

    refute entry.key?(:userApiKey)
    refute entry.key?(:mail)
    assert entry.key?(:uid)
  end

  def test_line_without_separator_raises
    error = assert_raises(LdifParser::ParseError) { parse("dn: cn=a\n-\n") }
    assert_match(/line 2/, error.message)
  end

  def test_attribute_outside_entry_raises
    assert_raises(LdifParser::ParseError) { parse("cn: a\n") }
  end
end
