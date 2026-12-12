module OptionsHelper
  SERIES_TYPES = { "W" => "недельная", "M" => "месячная", "Q" => "квартальная" }.freeze
  EXEC_TYPES = { "A" => "американская", "E" => "европейская" }.freeze
  MARGIN_STYLES = { "M" => "маржируемая", "P" => "премиальная" }.freeze

  def option_series_label(series)
    [
      series.expiration_date.strftime("%d.%m.%Y"),
      option_series_type(series),
      series.on_spot? ? "спот #{series.underlying_asset}" : "фьючерс #{series.underlying_asset}"
    ].join(" · ")
  end

  def option_series_description(series)
    [
      "#{option_series_type(series)} серия",
      option_exec_type(series),
      option_margin_style(series),
      "базовый актив #{series.underlying_asset}"
    ].join(" · ")
  end

  def option_series_type(series)
    SERIES_TYPES.fetch(series.series_type, "серия")
  end

  def option_exec_type(series)
    EXEC_TYPES.fetch(series.exec_type, series.exec_type)
  end

  def option_margin_style(series)
    MARGIN_STYLES.fetch(series.margin_style, series.margin_style)
  end

  def option_board_rows(board)
    calls = board.call_quotes.index_by { |quote| quote.strike.round(6) }
    puts_ = board.put_quotes.index_by { |quote| quote.strike.round(6) }

    (calls.keys | puts_.keys).sort.map do |strike|
      { strike: strike, call: calls[strike], put: puts_[strike] }
    end
  end

  def option_quote_cells(quote, fair_value: nil)
    safe_join([
      tag.td(option_price(quote&.theoretical_price), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums"),
      option_model_cell(quote, fair_value),
      tag.td(option_volatility(quote&.volatility), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums text-slate-500"),
      tag.td(option_price(quote&.bid), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums"),
      tag.td(option_price(quote&.offer), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums"),
      tag.td(option_integer(quote&.open_position), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums")
    ])
  end

  def option_model_cell(quote, fair_value)
    tag.td(
      option_model_price(fair_value&.fair_price),
      class: "whitespace-nowrap px-3 py-2 text-right tabular-nums text-slate-700",
      title: option_model_tooltip(quote, fair_value)
    )
  end

  def option_model_price(value)
    return empty_cell if value.nil?

    number_with_precision(value, precision: 2, delimiter: " ", separator: ",")
  end

  def option_model_tooltip(quote, fair_value)
    return if fair_value.nil?

    parts = [ "Модель: #{option_model_price(fair_value.fair_price)}" ]
    market = quote&.theoretical_price

    if market.present?
      difference = fair_value.fair_price - market.to_f
      percent = market.to_f.zero? ? 0.0 : difference / market.to_f * 100.0
      parts << "теор.: #{option_model_price(market)}"
      parts << "Δ #{option_change(difference)} (#{option_change(percent)}%)"
    end

    parts << "срок: #{format_option_days(fair_value.time_to_expiry)}"
    parts.join(" · ")
  end

  def option_pricing_model_name(underlying_type)
    underlying_type == "F" ? "Black–76" : "Black–Scholes"
  end

  def option_price(value)
    return empty_cell if blank_number?(value)

    number_with_precision(value, precision: 2, delimiter: " ", separator: ",")
  end

  def option_strike(value)
    return empty_cell if value.nil?

    number_with_precision(
      value,
      precision: 2,
      strip_insignificant_zeros: true,
      delimiter: " ",
      separator: ","
    )
  end

  def option_integer(value)
    return empty_cell if blank_number?(value)

    number_with_delimiter(value.to_i, delimiter: " ")
  end

  def option_volatility(value)
    return empty_cell if blank_number?(value)

    "#{number_with_precision(value, precision: 1, delimiter: " ", separator: ",")}%"
  end

  def option_open_positions(board, volume)
    return volume.open_position if volume

    (board.call_quotes + board.put_quotes).sum { |quote| quote.open_position.to_i }
  end

  def option_open_interest_map(board)
    rows = option_board_rows(board)
    max_oi = rows.flat_map { |row| [ open_interest(row[:call]), open_interest(row[:put]) ] }.max.to_i
    return if rows.empty? || max_oi.zero?

    geometry = open_interest_geometry(rows, max_oi)

    tag.svg(
      viewBox: "0 0 #{geometry[:width]} #{geometry[:height]}",
      class: "h-auto w-full",
      role: "img",
      "aria-label": "Карта открытых позиций"
    ) do
      safe_join([
        tag.text("Put", x: geometry[:plot_left], y: 18, fill: "#e11d48", "font-size": 12, "font-weight": 600),
        tag.text("Call", x: geometry[:plot_right], y: 18, fill: "#059669", "font-size": 12, "font-weight": 600, "text-anchor": "end"),
        tag.text("Открытые позиции по страйкам", x: geometry[:center_x], y: 18, fill: "#64748b", "font-size": 12, "text-anchor": "middle"),
        tag.line(
          x1: geometry[:center_x], x2: geometry[:center_x],
          y1: geometry[:top] - 8, y2: geometry[:height] - geometry[:bottom],
          stroke: "#cbd5e1", "stroke-width": 1
        ),
        rows.each_with_index.map { |row, index| open_interest_row(row, index, geometry) }
      ])
    end
  end

  def option_underlying_chart(candles, central_strike: nil)
    return if candles.empty?

    geometry = underlying_chart_geometry(candles, central_strike)

    tag.svg(
      viewBox: "0 0 #{geometry[:width]} #{geometry[:height]}",
      class: "h-auto w-full",
      role: "img",
      "aria-label": "График цены базового актива"
    ) do
      safe_join([
        tag.text("Цена базового актива", x: geometry[:plot_left], y: 16, fill: "#64748b", "font-size": 12),
        underlying_chart_grid(geometry),
        underlying_strike_line(geometry, central_strike),
        underlying_candles(candles, geometry),
        underlying_date_axis(candles, geometry)
      ])
    end
  end

  def option_underlying_summary(candles)
    return if candles.empty?

    first = candles.first
    last = candles.last
    change = last.close.to_f - first.open.to_f
    percent = first.open.to_f.zero? ? 0.0 : change / first.open.to_f * 100.0

    {
      change: change,
      percent: percent,
      high: candles.filter_map(&:high).max,
      low: candles.filter_map(&:low).min,
      close: last.close.to_f
    }
  end

  def option_change(value)
    return empty_cell if value.nil?

    prefix = value.positive? ? "+" : ""
    "#{prefix}#{number_with_precision(value, precision: 2, delimiter: " ", separator: ",", strip_insignificant_zeros: true)}"
  end

  private

  def format_option_days(time_to_expiry)
    days = (time_to_expiry * Moex::OptionPricer::DAYS_PER_YEAR).round
    days.zero? ? "экспирация" : "#{days} дн."
  end

  def underlying_chart_geometry(candles, central_strike)
    width = 1000
    height = 320
    top = 40
    bottom = 284
    plot_left = 8
    plot_right = 912
    min_price, max_price = underlying_price_range(candles, central_strike)

    {
      width: width,
      height: height,
      top: top,
      bottom: bottom,
      plot_left: plot_left,
      plot_right: plot_right,
      min_price: min_price,
      max_price: max_price,
      slot: (plot_right - plot_left).to_f / candles.size,
      body_width: ((plot_right - plot_left).to_f / candles.size * 0.62).clamp(3, 24)
    }
  end

  def underlying_price_range(candles, central_strike)
    values = candles.flat_map { |candle| [ candle.high, candle.low ] }.filter_map { |value| value&.to_f }
    values << central_strike.to_f if central_strike.present?
    values << candles.first.close.to_f if values.empty?

    min_price, max_price = values.minmax

    if max_price == min_price
      padding = [ max_price.abs * 0.01, 1 ].max
    else
      padding = (max_price - min_price) * 0.05
    end

    [ min_price - padding, max_price + padding ]
  end

  def underlying_price_y(value, geometry)
    ratio = (value.to_f - geometry[:min_price]) / (geometry[:max_price] - geometry[:min_price])
    geometry[:bottom] - ratio * (geometry[:bottom] - geometry[:top])
  end

  def underlying_chart_grid(geometry)
    ticks = 4

    (0...ticks).flat_map do |index|
      ratio = index.to_f / (ticks - 1)
      y = geometry[:bottom] - ratio * (geometry[:bottom] - geometry[:top])
      value = geometry[:min_price] + ratio * (geometry[:max_price] - geometry[:min_price])

      [
        tag.line(
          x1: geometry[:plot_left], x2: geometry[:plot_right], y1: y, y2: y,
          stroke: "#e2e8f0", "stroke-width": 1
        ),
        tag.text(underlying_axis_price(value), x: geometry[:plot_right] + 10, y: y + 4, fill: "#64748b", "font-size": 11)
      ]
    end
  end

  def underlying_axis_price(value)
    precision = value.abs >= 1000 ? 0 : 2

    number_with_precision(
      value,
      precision: precision,
      strip_insignificant_zeros: true,
      delimiter: " ",
      separator: ","
    )
  end

  def underlying_strike_line(geometry, central_strike)
    return [] if central_strike.nil?

    y = underlying_price_y(central_strike, geometry)

    [
      tag.line(
        x1: geometry[:plot_left], x2: geometry[:plot_right], y1: y, y2: y,
        stroke: "#d97706", "stroke-width": 1, "stroke-dasharray": "4 4"
      ),
      tag.text(
        "Страйк #{option_strike(central_strike)}", x: geometry[:plot_left] + 6,
        y: [ y - 6, geometry[:top] + 8 ].max,
        fill: "#b45309", "font-size": 11
      )
    ]
  end

  def underlying_candles(candles, geometry)
    candles.each_with_index.map do |candle, index|
      x = geometry[:plot_left] + geometry[:slot] * (index + 0.5)
      color = candle.close.to_f >= candle.open.to_f ? "#059669" : "#e11d48"
      body_top = underlying_price_y([ candle.open, candle.close ].max, geometry)
      body_bottom = underlying_price_y([ candle.open, candle.close ].min, geometry)
      body_height = [ body_bottom - body_top, 1.0 ].max

      tag.g(safe_join([
        tag.title(underlying_candle_tooltip(candle)),
        tag.line(
          x1: x, x2: x,
          y1: underlying_price_y(candle.high, geometry),
          y2: underlying_price_y(candle.low, geometry),
          stroke: color, "stroke-width": 1.2
        ),
        tag.rect(
          x: x - geometry[:body_width] / 2, y: body_top,
          width: geometry[:body_width], height: body_height,
          fill: color, rx: 1
        )
      ]))
    end
  end

  def underlying_date_axis(candles, geometry)
    step = [ (candles.size / 8.0).ceil, 1 ].max

    candles.each_with_index.filter_map do |candle, index|
      next unless (index % step).zero? || index == candles.size - 1

      x = geometry[:plot_left] + geometry[:slot] * (index + 0.5)
      tag.text(
        candle.date.strftime("%d.%m"), x: x, y: geometry[:height] - 8,
        fill: "#64748b", "font-size": 11, "text-anchor": "middle"
      )
    end
  end

  def underlying_candle_tooltip(candle)
    [
      candle.date.strftime("%d.%m.%Y"),
      "O #{option_strike(candle.open)}",
      "H #{option_strike(candle.high)}",
      "L #{option_strike(candle.low)}",
      "C #{option_strike(candle.close)}",
      "объём #{number_with_delimiter(candle.volume.to_i, delimiter: " ")}"
    ].join(" · ")
  end

  def open_interest(quote)
    quote&.open_position.to_i
  end

  def open_interest_geometry(rows, max_oi)
    width = 1000
    top = 44
    bottom = 16
    row_height = rows.size > 40 ? [ 640.0 / rows.size, 8 ].max : 24
    bar_height = [ row_height - 8, 3 ].max
    center_x = width / 2
    strike_half = 48
    gap = 8
    label_width = 72
    plot_left = 16
    plot_right = width - 16
    put_end = center_x - strike_half - gap
    call_start = center_x + strike_half + gap
    max_bar = [ put_end - plot_left - label_width, plot_right - call_start - label_width ].min

    {
      width: width,
      height: top + rows.size * row_height + bottom,
      top: top,
      bottom: bottom,
      row_height: row_height,
      bar_height: bar_height,
      center_x: center_x,
      plot_left: plot_left,
      plot_right: plot_right,
      put_end: put_end,
      call_start: call_start,
      max_bar: max_bar,
      max_oi: max_oi
    }
  end

  def open_interest_row(row, index, geometry)
    y = geometry[:top] + index * geometry[:row_height]
    bar_y = y + (geometry[:row_height] - geometry[:bar_height]) / 2.0
    call_oi = open_interest(row[:call])
    put_oi = open_interest(row[:put])
    call_width = geometry[:max_bar] * call_oi / geometry[:max_oi].to_f
    put_width = geometry[:max_bar] * put_oi / geometry[:max_oi].to_f
    baseline = y + geometry[:row_height] / 2.0 + 4

    safe_join([
      tag.rect(
        x: 0, y: y, width: geometry[:width], height: geometry[:row_height],
        fill: index.even? ? "#f8fafc" : "#ffffff"
      ),
      open_interest_bar(row[:strike], "Call", call_oi, call_width, bar_y, geometry, x: geometry[:call_start], color: "#059669"),
      open_interest_bar(row[:strike], "Put", put_oi, put_width, bar_y, geometry, x: geometry[:put_end] - put_width, color: "#e11d48"),
      tag.text(
        option_strike(row[:strike]), x: geometry[:center_x], y: baseline,
        fill: "#0f172a", "font-size": 11, "font-weight": 500, "text-anchor": "middle"
      ),
      call_oi.positive? ? tag.text(option_integer(call_oi), x: geometry[:call_start] + call_width + 6, y: baseline, fill: "#047857", "font-size": 10, "text-anchor": "start") : nil,
      put_oi.positive? ? tag.text(option_integer(put_oi), x: geometry[:put_end] - put_width - 6, y: baseline, fill: "#be123c", "font-size": 10, "text-anchor": "end") : nil
    ])
  end

  def open_interest_bar(strike, side, open_interest, width, y, geometry, x:, color:)
    return if open_interest.zero?

    tag.g(safe_join([
      tag.title("#{side} · страйк #{option_strike(strike)} · ОИ #{option_integer(open_interest)}"),
      tag.rect(
        x: x, y: y, width: [ width, 1 ].max, height: geometry[:bar_height],
        fill: color, opacity: 0.8, rx: 2
      )
    ]))
  end

  def blank_number?(value)
    value.nil? || value.to_f.zero?
  end
end
