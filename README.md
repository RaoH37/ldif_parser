# ldif_parser
`LdifParser` is a simple class to parse ldif file

```ruby
require 'ldif_parser'

ldif_path = '/tmp/ldap.bak'
LdifParser.open(ldif_path, only: %w[displayName givenName sn mail]).each do |entry|
  p entry
end
```

## Installation

```console
$ gem install ldif_parser
```

## Usage

`LdifParser` streams the file: it reads one line at a time and keeps only the current entry in memory,
so memory usage stays flat whatever the size of the file.

`LdifParser` is `Enumerable`: `each` without a block returns an `Enumerator`, and `lazy`, `select`, `first`... work.

```ruby
LdifParser.open(ldif_path, only: %w[mail]).lazy.select { |entry| entry[:mail] }.first(10)
```

`LdifParser.new` also accepts an LDIF `String` or any IO, pipes included:

```ruby
IO.popen(['bzcat', 'ldap.ldif.bz2']) do |io|
  LdifParser.new(io).each { |entry| p entry.dn }
end
```

`LdifParser.open` reads gzip files directly, multi-member ones included. The compression is detected from the content
of the file, not from its extension. Memory usage stays flat, and reading is about 10% slower than an uncompressed file.

```ruby
LdifParser.open('ldap.ldif.gz').each { |entry| p entry.dn }
```

Each entry is a `LdifParser::Entry` (a `Hash`): `:dn` holds a `String`, every other attribute an `Array` of values.
`entry.get('givenname')` looks an attribute up case-insensitively.

A malformed line raises `LdifParser::ParseError` with its line number.

## Options

- minimized: replace every array holding a single value with that value
- only: keep only the specified ldap attributes (case-insensitive, `dn` is always kept)
- except: ignore the specified ldap attributes (case-insensitive)
- object_classes: keep only the entries having at least one of these object classes (case-insensitive)
- base: keep only the entries under this DN (case-insensitive, spaces around `,` and `=` are ignored)
- scope: with `base`, `:sub` (default) keeps the base entry and all its descendants, `:one` its direct children only,
  `:base` the base entry only

The ignored attributes are dropped as soon as their name is read: their values are neither copied nor decoded.

The rejected entries are skipped as soon as possible: right after their dn for `base`, right after their last
`objectClass` line for `object_classes`. The rest of a skipped entry is read but never parsed.
`object_classes` assumes the `objectClass` values of an entry are on consecutive lines, as LDAP tools such as
`slapcat` and `ldapsearch` write them.

```ruby
LdifParser.open(ldif_path, object_classes: %w[zimbraAccount], base: 'ou=people,dc=example,dc=com',
                           only: %w[mail zimbraMailStatus]).each do |entry|
  p entry
end
```

## Speed test

````bash
$ time ruby test/speed.rb 
ruby -v => 3.1.6p260
wc -l $path => 1000000

real    0m4,562s
user    0m4,457s
sys     0m0,091s
````

## License

`ldif_parser` is released under the [MIT License](LICENSE). Versions before 2.0.0 were released under the GPL-3.0.
