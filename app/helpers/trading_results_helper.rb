module TradingResultsHelper
  WEEKDAYS = %w[воскресенье понедельник вторник среда четверг пятница суббота].freeze

  def russian_date(date)
    "#{date.strftime("%d.%m.%Y")}, #{WEEKDAYS.fetch(date.wday)}"
  end

  def format_price(value, currency)
    return empty_cell if value.nil?

    unit = currency == "USD" ? "$" : "₽"
    number = number_with_delimiter(value, delimiter: " ", separator: ",")

    safe_join([
      number,
      tag.span(unit, class: "ml-1 text-xs font-normal text-slate-400")
    ])
  end

  def format_turnover(result)
    return empty_cell if result.turnover.nil? || result.turnover.zero?

    format_price(result.turnover, result.currency)
  end

  def empty_cell
    tag.span("—", class: "text-slate-300")
  end
end
