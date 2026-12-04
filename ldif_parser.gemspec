# frozen_string_literal: true

require_relative 'lib/version'

Gem::Specification.new do |spec|
  spec.name = 'ldif_parser'
  spec.version = LdifParser.gem_version
  spec.authors = ['Maxime Désécot']
  spec.email = ['maxime.desecot@gmail.com']

  spec.summary = 'LDIF parser'
  spec.description = 'Simple class to parse ldif file'
  spec.homepage = 'https://github.com/RaoH37/ldif_parser'
  spec.license = 'MIT'

  spec.required_ruby_version = '>= 3.3.14'
  spec.required_rubygems_version = '>= 1.8.11'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = spec.homepage

  spec.files = Dir.glob('lib/**/*.rb', base: __dir__) + %w[bin/ldif_parser VERSION README.md LICENSE]
  spec.bindir = 'bin'
  spec.executables = ['ldif_parser']

  spec.require_paths = ['lib']
end
