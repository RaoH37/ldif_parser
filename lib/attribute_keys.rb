# frozen_string_literal: true

class LdifParser
  # Maps raw attribute names to Hash keys: :dn, a Symbol, or false when the attribute is filtered out.
  class AttributeKeys
    def initialize(only: [], except: [])
      @only = name_set(only)
      @except = name_set(except)
      @keys = {}
    end

    def [](name)
      @keys.fetch(name) { @keys[name] = build(name) }
    end

    private

    def name_set(names)
      names = Array(names)
      names.empty? ? nil : names.to_set { |name| name.to_s.downcase }
    end

    def build(name)
      return :dn if name.casecmp?('dn')

      downcased = name.downcase
      return false if @only && !@only.include?(downcased)
      return false if @except&.include?(downcased)

      name.to_sym
    end
  end
end
