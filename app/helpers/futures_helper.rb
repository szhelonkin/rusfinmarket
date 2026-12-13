module FuturesHelper
  def future_price(value)
    format_price(value, "SUR")
  end

  def future_integer(value)
    return empty_cell if value.nil?

    number_with_delimiter(value.to_i, delimiter: " ")
  end

  def future_day_percent(result)
    return 0.0 if result.nil?

    result.change_percent.to_f
  end

  # ISS reports CHANGE as a percentage of the previous close, so the absolute
  # move is reconstructed from the current close and that percentage.
  def future_day_change(result)
    percent = future_day_percent(result)
    return 0.0 if result.nil? || percent <= -100.0

    (result.close.to_f * percent / (100.0 + percent)).round(2)
  end

  def future_change_text(value)
    return empty_cell if value.nil?

    prefix = "+" if value.to_f.positive?
    safe_join([ prefix, future_price(value) ].compact)
  end
end
