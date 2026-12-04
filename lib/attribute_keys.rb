# frozen_string_literal: true

class LdifParser
  # Maps raw attribute names to an Attribute, or to false when the attribute can be skipped entirely.
  class AttributeKeys
    Attribute = Data.define(:key, :kept, :object_class)
    DN = Attribute.new(key: :dn, kept: true, object_class: false)

    def initialize(only: [], except: [], object_classes: false)
      @only = name_set(only)
      @except = name_set(except)
      @object_classes = object_classes
      @attributes = {}
    end

    def [](name)
      @attributes.fetch(name) { @attributes[name] = build(name) }
    end

    private

    def name_set(names)
      names = Array(names)
      names.empty? ? nil : names.to_set { |name| name.to_s.downcase }
    end

    def build(name)
      return DN if name.casecmp?('dn')

      downcased = name.downcase
      kept = kept?(downcased)
      object_class = @object_classes && downcased == 'objectclass'
      return false unless kept || object_class

      Attribute.new(key: name.to_sym, kept:, object_class:)
    end

    def kept?(downcased)
      return false if @only && !@only.include?(downcased)

      !@except&.include?(downcased)
    end
  end
end
