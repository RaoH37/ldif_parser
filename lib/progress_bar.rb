# frozen_string_literal: true

require 'io/console'

class LdifParser
  # Draws a progress bar on a single terminal line: label, bar, percent, then remaining or total time.
  class ProgressBar
    DEFAULT_WIDTH = 80
    BAR_WIDTH = (10..50)

    def initialize(io, label: nil, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
      @io = io
      @label = label
      @clock = clock
      @started_at = clock.call
      @drawn = false
    end

    def update(ratio)
      @io.print("\r#{line(ratio.clamp(0.0, 1.0))}")
      @drawn = true
    end

    def finish
      @io.puts if @drawn
      @drawn = false
    end

    private

    def line(ratio)
      elapsed = @clock.call - @started_at
      time = ratio >= 1.0 ? duration(elapsed) : "ETA #{eta(ratio, elapsed)}"
      suffix = format(' %<percent>3d%% %<time>s', percent: ratio * 100, time:)
      prefix = @label ? "#{@label} " : ''
      "#{prefix}#{bar(ratio, width - prefix.size - suffix.size)}#{suffix}"
    end

    def bar(ratio, size)
      size = (size - 2).clamp(BAR_WIDTH)
      filled = (ratio * size).floor
      "[#{'#' * filled}#{'.' * (size - filled)}]"
    end

    def eta(ratio, elapsed)
      ratio.positive? ? duration(elapsed * (1 - ratio) / ratio) : '--:--'
    end

    def duration(seconds)
      minutes, seconds = seconds.round.divmod(60)
      hours, minutes = minutes.divmod(60)
      return format('%<hours>d:%<minutes>02d:%<seconds>02d', hours:, minutes:, seconds:) if hours.positive?

      format('%<minutes>02d:%<seconds>02d', minutes:, seconds:)
    end

    def width
      columns = @io.winsize[1] if @io.respond_to?(:winsize) && @io.tty?
      columns&.positive? ? columns - 1 : DEFAULT_WIDTH
    rescue SystemCallError, IOError
      DEFAULT_WIDTH
    end
  end
end
