# frozen_string_literal: true

require_relative 'test_helper'

class TestEntryKeys < Minitest::Test
  def parse(str, **)
    LdifParser.new(str, **).to_a
  end

  def entry
    parse(LDIF_ENTRY_STR).first
  end

  def test_insensitive_key
    assert_equal entry[:uuid], entry.get('UUID')
    assert_equal entry[:givenName], entry.get('givenname')
    assert_equal entry[:givenName], entry.get(:GIVENNAME)
  end

  def test_get_missing_key
    assert_nil entry.get('missing')
  end

  def test_downcased_keys
    entry = parse(LDIF_ENTRY_STR, keys: :downcase).first

    assert_equal ['maxime'], entry[:givenname]
    assert_equal 'uid=maxime,ou=people,dc=desecot,dc=fr', entry.dn
    refute entry.key?(:givenName)
  end

  def test_downcased_keys_merge_names_differing_by_case
    assert_equal({ dn: 'cn=a', mail: %w[a b] }, parse("dn: cn=a\nmail: a\nMAIL: b\n", keys: :downcase).first)
  end

  def test_invalid_keys_option
    assert_raises(ArgumentError) { LdifParser.new(LDIF_ENTRY_STR, keys: :upcase) }
  end
end
