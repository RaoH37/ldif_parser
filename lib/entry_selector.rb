# frozen_string_literal: true

class LdifParser
  # Decides, as early as possible, whether an entry is kept, from its dn and its objectClass values.
  class EntrySelector
    SCOPES = %i[base one sub].freeze
    RDN_SEPARATOR = /(?<!\\),/

    def initialize(object_classes: [], base: nil, scope: :sub)
      raise ArgumentError, "scope must be one of #{SCOPES.join(', ')}" unless SCOPES.include?(scope)

      classes = Array(object_classes)
      @object_classes = classes.empty? ? nil : classes.to_set { |name| name.to_s.downcase }
      @base_rdns = base && rdns(base)
      @base_suffix = ",#{@base_rdns.join(',')}" if @base_rdns&.any?
      @scope = scope
    end

    def object_classes?
      !@object_classes.nil?
    end

    def start_entry
      @class_state = :none
    end

    def dn_kept?(entry_dn)
      return true unless @base_rdns

      depth = simple_dn?(entry_dn) ? simple_depth(entry_dn.downcase) : depth(entry_dn)
      return false unless depth

      @scope == :sub || depth == (@scope == :one ? 1 : 0)
    end

    def object_class(value)
      return if @class_state == :matched

      @class_state = @object_classes.include?(value.downcase) ? :matched : :seen
    end

    def object_classes_rejected?
      @class_state == :seen
    end

    def kept?
      @object_classes.nil? || @class_state == :matched
    end

    private

    def simple_dn?(entry_dn)
      @base_suffix && !entry_dn.include?(' ') && !entry_dn.include?('\\')
    end

    def simple_depth(entry_dn)
      return 0 if entry_dn.bytesize == @base_suffix.bytesize - 1 && @base_suffix.end_with?(entry_dn)
      return unless entry_dn.end_with?(@base_suffix)

      entry_dn.count(',') - @base_rdns.size + 1
    end

    def depth(entry_dn)
      rdns = rdns(entry_dn)
      depth = rdns.size - @base_rdns.size
      depth if depth >= 0 && rdns.last(@base_rdns.size) == @base_rdns
    end

    def rdns(name)
      name.split(RDN_SEPARATOR).map { |rdn| rdn.strip.sub(/\s*=\s*/, '=').downcase }
    end
  end
end
