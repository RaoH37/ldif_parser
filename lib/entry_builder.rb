# frozen_string_literal: true

require_relative 'attribute_keys'
require_relative 'entry'
require_relative 'entry_selector'

class LdifParser
  # Builds entries from decoded attribute values, and drops those the selector rejects.
  class EntryBuilder
    DN = AttributeKeys::DN

    def initialize(selector, minimized: false)
      @selector = selector
      @minimized = minimized
      @object_classes = selector.object_classes?
      reset
    end

    def reset
      @entry = nil
      @skipping = false
    end

    def open?
      !@entry.nil?
    end

    def skipping?
      @skipping
    end

    def start
      previous = finish
      @entry = Entry.new
      @selector.start_entry
      previous
    end

    def add(attribute, value)
      return add_dn(value) if attribute.equal?(DN)

      @selector.object_class(value) if attribute.object_class
      (@entry[attribute.key] ||= []) << value if attribute.kept
    end

    def reject?(attribute)
      return false unless @object_classes && @selector.object_classes_rejected?
      return false if attribute.is_a?(AttributeKeys::Attribute) && attribute.object_class

      skip
      true
    end

    def finish
      entry = @entry
      reset
      return unless entry && @selector.kept?

      entry.minimize! if @minimized
      entry
    end

    private

    def add_dn(value)
      return skip unless @selector.dn_kept?(value)

      @entry[:dn] = value
    end

    def skip
      @entry = nil
      @skipping = true
    end
  end
end
