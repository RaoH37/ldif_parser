# frozen_string_literal: true

class LdifParser
  # Tracks how much of the input has been read, and reports it at most once per percent.
  class Progress
    INTERVAL = 1024

    def initialize(input, callback = nil)
      @input = input
      @callback = callback
      reset
    end

    def ratio
      size = @input.size if @input.respond_to?(:size) && @input.respond_to?(:pos)
      return unless size&.positive?

      [@input.pos.fdiv(size), 1.0].min
    rescue IOError, SystemCallError
      nil
    end

    def reset
      @ticks = 0
      @percent = nil
    end

    def tick
      return unless @callback

      @ticks += 1
      report(ratio) if (@ticks % INTERVAL).zero?
    end

    def finish
      report(1.0) if @callback && ratio
    end

    private

    def report(ratio)
      return unless ratio

      percent = (ratio * 100).floor
      return if percent == @percent

      @percent = percent
      @callback.call(ratio)
    end
  end
end
