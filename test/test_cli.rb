# frozen_string_literal: true

require_relative 'test_helper'
require 'cli'
require 'json'
require 'tempfile'

class TestCLI < Minitest::Test
  LDIF = <<~LDIF
    dn: uid=alice,ou=people,dc=example
    objectClass: inetOrgPerson
    uid: alice
    Mail: alice@example.com
    Mail: a@example.com
    description: say "hi", alice

    dn: cn=admins,ou=groups,dc=example
    objectClass: groupOfNames
    cn: admins

    dn: uid=bob,ou=people,dc=example
    objectClass: inetOrgPerson
    uid: bob
    jpegPhoto:: /9j/4A==
  LDIF

  def run_cli(*argv, stdin: LDIF)
    stdout = StringIO.new
    stderr = StringIO.new
    status = LdifParser::CLI.new(stdout:, stderr:, stdin: StringIO.new(stdin)).run(argv)
    [status, stdout.string, stderr.string]
  end

  def test_jsonl_from_stdin
    status, out, = run_cli('-o', 'uid')
    entries = out.lines.map { JSON.parse(_1) }

    assert_equal 0, status
    assert_equal [{ 'dn' => 'uid=alice,ou=people,dc=example', 'uid' => ['alice'] },
                  { 'dn' => 'cn=admins,ou=groups,dc=example' },
                  { 'dn' => 'uid=bob,ou=people,dc=example', 'uid' => ['bob'] }], entries
  end

  def test_jsonl_minimized_and_downcased
    _, out, = run_cli('-m', '-d', '-c', 'inetOrgPerson', '-o', 'uid,mail')

    assert_equal({ 'dn' => 'uid=alice,ou=people,dc=example', 'uid' => 'alice',
                   'mail' => ['alice@example.com', 'a@example.com'] }, JSON.parse(out.lines.first))
  end

  def test_binary_values_are_base64_encoded
    _, out, = run_cli('-b', 'uid=bob,ou=people,dc=example', '-s', 'base', '-o', 'jpegPhoto')

    assert_equal ['/9j/4A=='], JSON.parse(out)['jpegPhoto']
  end

  def test_csv
    _, out, = run_cli('-f', 'csv', '-o', 'uid,mail,description', '-b', 'ou=people,dc=example')

    assert_equal <<~CSV, out
      dn,uid,mail,description
      "uid=alice,ou=people,dc=example",alice,alice@example.com|a@example.com,"say ""hi"", alice"
      "uid=bob,ou=people,dc=example",bob,,
    CSV
  end

  def test_csv_needs_only
    status, _, err = run_cli('-f', 'csv')

    assert_equal 1, status
    assert_match(/needs --only/, err)
  end

  def test_dn_and_count_formats
    assert_equal "cn=admins,ou=groups,dc=example\n", run_cli('-f', 'dn', '-c', 'groupOfNames')[1]
    assert_equal "2\n", run_cli('-f', 'count', '-b', 'ou=people,dc=example', '-s', 'one')[1]
  end

  def test_reads_files_and_reports_progress
    Tempfile.create(['test', '.ldif']) do |file|
      file.write(LDIF)
      file.flush
      _, out, err = run_cli('-f', 'count', '-p', file.path, file.path)

      assert_equal "3\n3\n", out
      assert_match(/100%/, err)
    end
  end

  def test_errors
    assert_match(/No such file/, run_cli('missing.ldif')[2])
    assert_match(/line 2: missing ":"/, run_cli(stdin: "dn: cn=a\n-\n")[2])
    assert_equal 1, run_cli('--scope', 'subtree')[0]
  end
end
