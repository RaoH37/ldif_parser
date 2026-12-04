# frozen_string_literal: true

class LdifParser
  # An LDIF record: :dn holds a String, every other attribute an Array of values.
  class Entry < Hash
    def dn
      self[:dn]
    end

    def get(key)
      key = key.to_sym
      fetch(key) { find { |name, _| name.casecmp?(key) }&.last }
    end

    def minimize!
      transform_values! { |value| value.is_a?(Array) && value.size == 1 ? value.first : value }
    end
  end
end
