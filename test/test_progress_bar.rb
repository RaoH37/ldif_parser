# frozen_string_literal: true

require_relative 'test_helper'
require 'progress_bar'

class TestProgressBar < Minitest::Test
  def draw(*ratios, label: nil, elapsed: 30)
    io = StringIO.new
    now = 0
    bar = LdifParser::ProgressBar.new(io, label:, clock: -> { now })
    now = elapsed
    ratios.each { |ratio| bar.update(ratio) }
    bar.finish
    io.string
  end

  def test_draws_bar_percent_and_eta
    assert_equal "\r[#{'#' * 12}#{'.' * 38}]  25% ETA 01:30\n", draw(0.25)
  end

  def test_draws_label_and_total_time_when_done
    assert_equal "\rldap.ldif.gz [#{'#' * 50}] 100% 1:02:05\n", draw(1.0, label: 'ldap.ldif.gz', elapsed: 3725)
  end

  def test_redraws_on_the_same_line
    assert_equal 2, draw(0.1, 0.2).count("\r")
  end

  def test_unknown_eta_at_zero
    assert_match(/  0% ETA --:--/, draw(0.0))
  end

  def test_bar_shrinks_with_a_long_label
    line = draw(0.5, label: 'x' * 50)

    assert_equal 80, line.delete("\r\n").size
    assert_includes line, "[#{'#' * 6}#{'.' * 6}]"
  end

  def test_finish_without_update_prints_nothing
    assert_empty draw
  end
end
