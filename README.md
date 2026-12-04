# ldif_parser

A streaming LDIF parser for Ruby, built for very large files (several GB): it reads one line at a time, keeps only the
current entry in memory, and drops what you do not need (entries, attributes) as early as possible.

```ruby
require 'ldif_parser'

LdifParser.open('ldap.ldif.gz', object_classes: %w[inetOrgPerson], only: %w[uid mail]).each do |entry|
  puts "#{entry.dn}: #{entry[:mail]&.join(', ')}"
end
```

It also installs a `ldif_parser` command to filter an LDIF file and export it as CSV or JSON Lines:

```console
$ ldif_parser -c inetOrgPerson -o uid,mail -f csv ldap.ldif.gz > accounts.csv
```

## Installation

Requires Ruby 3.3.14 or later.

```console
$ gem install ldif_parser
```

## Usage

### Reading entries

`LdifParser.open` reads a file, plain or gzip-compressed. With a block, the file is closed when the block returns:

```ruby
LdifParser.open('ldap.ldif') do |parser|
  parser.each { |entry| p entry }
end
```

`LdifParser.new` reads an LDIF `String` or any IO, pipes included:

```ruby
IO.popen(['bzcat', 'ldap.ldif.bz2']) do |io|
  LdifParser.new(io).each { |entry| p entry.dn }
end
```

`LdifParser` is `Enumerable`: `each` without a block returns an `Enumerator`, and `lazy`, `select`, `first`... work.
Iterating again reads the input again from the start, except for pipes.

```ruby
LdifParser.open('ldap.ldif').lazy.select { |entry| entry[:mail] }.first(10)
```

### Entries

Each entry is a `LdifParser::Entry`, a `Hash` with:

- `:dn`: the dn, as a `String`;
- one key per attribute, as written in the file (`:givenName`), holding an `Array` of values.

```ruby
entry.dn               # => "uid=alice,ou=people,dc=example,dc=com"
entry[:mail]           # => ["alice@example.com", "a@example.com"]
entry.get('GIVENNAME') # => ["Alice"], case-insensitive lookup
```

Base64 values (`attr:: ...`) are decoded: as UTF-8 strings, or as binary strings (`Encoding::BINARY`) when they are not
valid UTF-8, such as `jpegPhoto`. Folded lines are unfolded, comments and the `version:` line are skipped, and both LF and
CRLF line endings are supported.

### Options

| Option | Default | Description |
|---|---|---|
| `only` | all | Keep only these attributes (case-insensitive). `dn` is always kept. |
| `except` | none | Drop these attributes (case-insensitive). |
| `object_classes` | all | Keep only the entries having at least one of these object classes (case-insensitive). |
| `base` | none | Keep only the entries under this dn (case-insensitive, spaces around `,` and `=` ignored). |
| `scope` | `:sub` | With `base`: `:sub` keeps the base entry and all its descendants, `:one` its direct children, `:base` the base entry only. |
| `keys` | `:original` | `:downcase` downcases attribute names, so that `entry[:givenname]` always works. |
| `minimized` | `false` | Replace every array holding a single value with that value. |
| `on_progress` | none | Callable receiving the ratio of the input already read, see [Progress](#progress). |

```ruby
LdifParser.open('ldap.ldif.gz',
                object_classes: %w[zimbraAccount],
                base: 'ou=people,dc=example,dc=com', scope: :one,
                only: %w[mail zimbraMailStatus],
                keys: :downcase).each do |entry|
  p entry
end
```

The filters are applied while reading, not after:

- an attribute dropped by `only` or `except` is skipped as soon as its name is read: its value is neither copied nor
  decoded;
- an entry rejected by `base` is skipped right after its dn, and an entry rejected by `object_classes` right after its
  last `objectClass` line: the rest of its lines is read but not parsed.

`object_classes` assumes that the `objectClass` values of an entry are on consecutive lines, as LDAP tools such as
`slapcat` and `ldapsearch` write them.

### Gzip files

`LdifParser.open` reads gzip files directly, multi-member ones included. The compression is detected from the content of
the file, not from its extension. Memory usage stays flat, and parsing is about 10% slower than with the uncompressed
file.

### Progress

`parser.progress` returns the ratio of the input already read (from `0.0` to `1.0`), or `nil` when the size of the input
is unknown (pipes). For a gzip file, it is computed on the compressed file.

The `on_progress` option is called with this ratio at most once per percent, and with `1.0` at the end:

```ruby
LdifParser.open('ldap.ldif.gz', on_progress: ->(ratio) { warn format('%3d%%', ratio * 100) }).each do |entry|
  # ...
end
```

### Errors

A malformed line raises `LdifParser::ParseError` with its line number:

```ruby
LdifParser.new("dn: cn=a\n-\n").to_a # => LdifParser::ParseError: line 2: missing ":" separator
```

An unknown option, or an invalid `scope` or `keys`, raises `ArgumentError`.

## Command line

`ldif_parser` reads the given LDIF files, plain or gzip-compressed, or its standard input without file (or with `-`),
and prints the entries as JSON Lines (default), CSV, dns only, or their count.

```console
$ ldif_parser -c zimbraAccount -b ou=people,dc=example,dc=com -o uid,mail -f csv -p ldap.ldif.gz > accounts.csv
$ ldif_parser -c zimbraAccount -f count ldap.ldif.gz
$ ldif_parser -o mail -m ldap.ldif | jq -r .mail
$ bzcat ldap.ldif.bz2 | ldif_parser -f dn
```

| Option | Description |
|---|---|
| `-o`, `--only ATTRS` | Keep only these attributes (comma-separated). |
| `-e`, `--except ATTRS` | Drop these attributes. |
| `-c`, `--object-class CLASSES` | Keep the entries having one of these object classes. |
| `-b`, `--base DN` | Keep the entries under this dn. |
| `-s`, `--scope SCOPE` | Scope under `--base`: `sub` (default), `one` or `base`. |
| `-f`, `--format FORMAT` | `jsonl` (default), `csv`, `dn` or `count`. |
| `-m`, `--minimized` | jsonl: a single value is printed without its array. |
| `-d`, `--downcase` | Downcase attribute names. |
| `--separator SEP` | csv: separator between the values of a multi-valued attribute (default: `\|`). |
| `-p`, `--progress` | Draw a progress bar on stderr. |
| `-v`, `--version` | Print the version. |

- **CSV**: `--only` is required and gives the columns, after `dn`. Fields holding a comma, a quote or a newline are
  quoted.
- **Binary values** are printed base64-encoded, in JSON Lines and in CSV.
- **Progress bar**: one line per file, with the estimated remaining time, then the total time. It is written on stderr,
  so it does not mix with a redirected output:

  ```console
  ldap.ldif.gz [###################...............................]  38% ETA 04:12
  ```

- **Exit status**: `0` on success, `1` on an invalid option, a missing file or a malformed LDIF line, with a message on
  stderr.

## Performance

Measured with Ruby 3.3 on a synthetic LDIF file of 1,000,000 lines (20,000 entries, 10% of them accounts):

| Reading | Time | Allocated objects |
|---|---|---|
| All entries, all attributes | 5.9 s | 3.9 M |
| `only: %w[mail]` | 3.2 s | 1.9 M |
| `object_classes:` + `only:` | 2.4 s | 1.4 M |
| `base:` | 2.4 s | 1.5 M |
| Same file, gzip-compressed, all entries | 6.6 s | |

Memory usage does not depend on the size of the file: about 13 MB for a plain file, 40 MB for a gzip file.

The best way to go faster is to filter: `object_classes`, `base` and `only` skip work that selecting entries in the
block cannot avoid.

## Upgrading from 1.x

- Options are now keywords: `LdifParser.new(input, only: [...])` instead of an options hash.
- `LdifParser::EntriesMaker` and `LdifParser::EntryMaker` are removed: use `LdifParser.new(string)`.
- A malformed line raises `LdifParser::ParseError` instead of returning an empty `Hash`.
- `only` always keeps the dn.
- Attribute names with hyphens or options (`cn;lang-fr`) are kept whole, and folded lines keep their inner spaces.

## Development

```console
$ bundle install
$ bundle exec ruby -Itest -Ilib -e 'Dir["test/test_*.rb"].grep_v(/benchmark/).each { require "./#{_1}" }'
$ bundle exec rubocop
$ bin/console
```

## License

`ldif_parser` is released under the [MIT License](LICENSE). Versions before 2.0.0 were released under the GPL-3.0.
