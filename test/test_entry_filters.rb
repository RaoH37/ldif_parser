# frozen_string_literal: true

require_relative 'test_helper'

class TestEntryFilters < Minitest::Test
  DIRECTORY = <<~LDIF
    dn: dc=example,dc=com
    objectClass: top
    objectClass: domain
    dc: example

    dn: ou=people,dc=example,dc=com
    objectClass: organizationalUnit
    ou: people

    dn: uid=alice,ou=people,dc=example,dc=com
    objectClass: inetOrgPerson
    objectClass: zimbraAccount
    uid: alice
    mail: alice@example.com

    dn: uid=bob, OU=People, DC=Example, DC=Com
    objectClass: inetOrgPerson
    uid: bob
    description: long
     folded value

    dn: cn=app,ou=apps,dc=example,dc=com
    objectClass: ZIMBRAACCOUNT
    cn: app

    dn: cn=sub,uid=alice,ou=people,dc=example,dc=com
    objectClass: device
    cn: sub
  LDIF

  def dns(**)
    LdifParser.new(DIRECTORY, **).map(&:dn)
  end

  def test_object_classes
    assert_equal %w[uid=alice,ou=people,dc=example,dc=com cn=app,ou=apps,dc=example,dc=com],
                 dns(object_classes: %w[zimbraAccount])
  end

  def test_several_object_classes
    assert_equal %w[dc=example,dc=com ou=people,dc=example,dc=com], dns(object_classes: %w[domain organizationalUnit])
  end

  def test_object_classes_with_only
    entries = LdifParser.new(DIRECTORY, object_classes: %w[zimbraAccount], only: %w[mail]).to_a

    assert_equal [{ dn: 'uid=alice,ou=people,dc=example,dc=com', mail: ['alice@example.com'] },
                  { dn: 'cn=app,ou=apps,dc=example,dc=com' }], entries
  end

  def test_object_class_after_other_attributes
    ldif = "dn: cn=a\ncn: a\nobjectClass: top\nobjectClass: person\nsn: a\n"

    assert_equal ['cn=a'], LdifParser.new(ldif, object_classes: %w[person]).map(&:dn)
  end

  def test_entry_without_object_class_is_rejected
    assert_empty LdifParser.new("dn: cn=a\ncn: a\n", object_classes: %w[person]).to_a
  end

  def test_rejected_entry_does_not_swallow_next_entry
    ldif = "dn: cn=a\nobjectClass: top\ncn: a\ndn: cn=b\nobjectClass: person\ncn: b\n"

    assert_equal [{ dn: 'cn=b', objectClass: %w[person], cn: ['b'] }],
                 LdifParser.new(ldif, object_classes: %w[person]).to_a
  end

  def test_base_with_sub_scope
    expected = ['ou=people,dc=example,dc=com', 'uid=alice,ou=people,dc=example,dc=com',
                'uid=bob, OU=People, DC=Example, DC=Com', 'cn=sub,uid=alice,ou=people,dc=example,dc=com']

    assert_equal expected, dns(base: 'ou=people,dc=example,dc=com')
  end

  def test_base_with_one_scope
    assert_equal ['uid=alice,ou=people,dc=example,dc=com', 'uid=bob, OU=People, DC=Example, DC=Com'],
                 dns(base: 'OU=People , dc=example,dc=com', scope: :one)
  end

  def test_base_with_base_scope
    assert_equal %w[ou=people,dc=example,dc=com], dns(base: 'ou=people,dc=example,dc=com', scope: :base)
  end

  def test_base_is_case_insensitive
    ldif = "dn: UID=X,OU=PEOPLE,DC=EXAMPLE,DC=COM\ncn: x\n"

    assert_equal ['UID=X,OU=PEOPLE,DC=EXAMPLE,DC=COM'],
                 LdifParser.new(ldif, base: 'ou=people,dc=example,dc=com').map(&:dn)
  end

  def test_base_does_not_match_a_partial_rdn
    ldif = "dn: uid=x,xou=people,dc=example,dc=com\ncn: x\n\ndn: xou=people,dc=example,dc=com\ncn: y\n"

    assert_empty LdifParser.new(ldif, base: 'ou=people,dc=example,dc=com').to_a
  end

  def test_empty_base_keeps_everything
    assert_equal 6, dns(base: '').size
    assert_empty dns(base: '', scope: :one)
  end

  def test_base_with_escaped_comma
    ldif = "dn: cn=Doe\\, John,ou=people,dc=example\ncn: x\n\ndn: cn=x,cn=Doe\\, John,ou=people,dc=example\n"

    assert_equal ['cn=Doe\\, John,ou=people,dc=example'],
                 LdifParser.new(ldif, base: 'cn=doe\\, john,ou=people,dc=example', scope: :base).map(&:dn)
  end

  def test_base_with_base64_dn
    ldif = "dn:: dWlkPWzDqWEsb3U9cGVvcGxlLGRjPWV4YW1wbGU=\ncn: x\n\ndn: uid=z,ou=other,dc=example\ncn: z\n"

    assert_equal ['uid=léa,ou=people,dc=example'], LdifParser.new(ldif, base: 'ou=people,dc=example').map(&:dn)
  end

  def test_base_and_object_classes
    assert_equal %w[uid=alice,ou=people,dc=example,dc=com],
                 dns(base: 'ou=people,dc=example,dc=com', object_classes: %w[zimbraAccount])
  end

  def test_invalid_scope
    assert_raises(ArgumentError) { LdifParser.new(DIRECTORY, base: 'dc=com', scope: :subtree) }
  end
end
