module CandleChartHelper
  WIDTH = 1000
  HEIGHT = 440
  PLOT_LEFT = 8
  PLOT_RIGHT = 912
  PRICE_TOP = 32
  PRICE_HEIGHT = 280
  VOLUME_GAP = 26
  VOLUME_HEIGHT = 70

  def candlestick_chart(candles, currency:, turnover: true)
    return if candles.empty?

    geometry = chart_geometry(candles, turnover: turnover)
    unit = currency == "USD" ? "$" : "₽"

    tag.svg(
      viewBox: "0 0 #{WIDTH} #{geometry[:height]}",
      class: "h-auto w-full",
      role: "img",
      "aria-label": "График цены и оборота"
    ) do
      safe_join([
        tag.text("Цена, #{unit}", x: PLOT_LEFT, y: 16, fill: "#64748b", "font-size": 12),
        geometry[:turnover] ? tag.text("Оборот, #{unit}", x: PLOT_LEFT, y: geometry[:volume_top] - 8, fill: "#64748b", "font-size": 12) : nil,
        price_grid(geometry),
        volume_axis(geometry),
        candle_bodies(candles, geometry, unit),
        date_axis(candles, geometry)
      ])
    end
  end

  def chart_summary(candles)
    first = candles.first
    last = candles.last
    change = last.close.to_f - first.open.to_f
    percent = first.open.to_f.zero? ? 0.0 : change / first.open.to_f * 100.0

    {
      close: last.close,
      change: change.round,
      percent: percent,
      high: candles.filter_map(&:high).max,
      low: candles.filter_map(&:low).min,
      turnover: candles.sum { |candle| candle.turnover.to_f }.round
    }
  end

  private

  def chart_geometry(candles, turnover: true)
    price_bottom = PRICE_TOP + PRICE_HEIGHT

    if turnover
      volume_top = price_bottom + VOLUME_GAP
      volume_bottom = volume_top + VOLUME_HEIGHT
      height = volume_bottom + 32
    else
      volume_top = nil
      volume_bottom = nil
      height = price_bottom + 32
    end

    plot_width = PLOT_RIGHT - PLOT_LEFT

    min_price = candles.filter_map(&:low).min || candles.first.close.to_f
    max_price = candles.filter_map(&:high).max || candles.first.close.to_f

    if max_price == min_price
      padding = [ max_price.abs * 0.01, 1 ].max
      min_price -= padding
      max_price += padding
    else
      padding = (max_price - min_price) * 0.05
      min_price -= padding
      max_price += padding
    end

    slot = plot_width.to_f / candles.size

    {
      height: height,
      turnover: turnover,
      price_bottom: price_bottom,
      volume_top: volume_top,
      volume_bottom: volume_bottom,
      min_price: min_price.to_f,
      max_price: max_price.to_f,
      max_turnover: [ candles.filter_map(&:turnover).max.to_f, 1.0 ].max,
      slot: slot,
      body_width: (slot * 0.62).clamp(3, 36)
    }
  end

  def price_y(value, geometry)
    span = geometry[:max_price] - geometry[:min_price]
    return geometry[:price_bottom] if span.zero?

    ratio = (value.to_f - geometry[:min_price]) / span
    geometry[:price_bottom] - ratio * PRICE_HEIGHT
  end

  def price_grid(geometry)
    ticks = 4

    (0...ticks).flat_map do |index|
      ratio = index.to_f / (ticks - 1)
      y = geometry[:price_bottom] - ratio * PRICE_HEIGHT
      value = geometry[:min_price] + ratio * (geometry[:max_price] - geometry[:min_price])

      [
        tag.line(x1: PLOT_LEFT, x2: PLOT_RIGHT, y1: y, y2: y, stroke: "#e2e8f0", "stroke-width": 1),
        tag.text(compact_amount(value), x: PLOT_RIGHT + 10, y: y + 4, fill: "#64748b", "font-size": 11)
      ]
    end
  end

  def volume_axis(geometry)
    return [] unless geometry[:turnover]

    [
      tag.line(x1: PLOT_LEFT, x2: PLOT_RIGHT, y1: geometry[:volume_top], y2: geometry[:volume_top], stroke: "#f1f5f9", "stroke-width": 1),
      tag.line(x1: PLOT_LEFT, x2: PLOT_RIGHT, y1: geometry[:volume_bottom], y2: geometry[:volume_bottom], stroke: "#cbd5e1", "stroke-width": 1),
      tag.text(compact_amount(geometry[:max_turnover]), x: PLOT_RIGHT + 10, y: geometry[:volume_top] + 4, fill: "#94a3b8", "font-size": 11),
      tag.text("0", x: PLOT_RIGHT + 10, y: geometry[:volume_bottom] + 4, fill: "#94a3b8", "font-size": 11)
    ]
  end

  def candle_bodies(candles, geometry, unit)
    candles.each_with_index.map do |candle, index|
      x = PLOT_LEFT + geometry[:slot] * (index + 0.5)
      color = candle.close.to_f >= candle.open.to_f ? "#059669" : "#e11d48"

      body_top = price_y([ candle.open, candle.close ].max, geometry)
      body_bottom = price_y([ candle.open, candle.close ].min, geometry)
      body_height = [ body_bottom - body_top, 1.0 ].max
      volume_height = geometry[:turnover] ? (candle.turnover.to_f / geometry[:max_turnover]) * VOLUME_HEIGHT : 0

      tag.g(safe_join([
        tag.title(candle_tooltip(candle, unit)),
        tag.line(
          x1: x, x2: x,
          y1: price_y(candle.high, geometry), y2: price_y(candle.low, geometry),
          stroke: color, "stroke-width": 1.2
        ),
        tag.rect(
          x: x - geometry[:body_width] / 2, y: body_top,
          width: geometry[:body_width], height: body_height,
          fill: color, rx: 1
        ),
        geometry[:turnover] ? tag.rect(
          x: x - geometry[:body_width] / 2, y: geometry[:volume_bottom] - volume_height,
          width: geometry[:body_width], height: volume_height,
          fill: color, opacity: 0.35, rx: 1
        ) : nil
      ]))
    end
  end

  def date_axis(candles, geometry)
    step = [ (candles.size / 8.0).ceil, 1 ].max

    candles.each_with_index.filter_map do |candle, index|
      next unless (index % step).zero? || index == candles.size - 1

      x = PLOT_LEFT + geometry[:slot] * (index + 0.5)
      tag.text(
        candle.date.strftime("%d.%m"), x: x, y: geometry[:height] - 8,
        fill: "#64748b", "font-size": 11, "text-anchor": "middle"
      )
    end
  end

  def candle_tooltip(candle, unit)
    [
      candle.date.strftime("%d.%m.%Y"),
      "O #{format_candle_number(candle.open)}",
      "H #{format_candle_number(candle.high)}",
      "L #{format_candle_number(candle.low)}",
      "C #{format_candle_number(candle.close)}",
      "оборот #{format_candle_number(candle.turnover)} #{unit}"
    ].join(" · ")
  end

  def format_candle_number(value)
    return "—" if value.nil?

    number_with_delimiter(value, delimiter: " ", separator: ",")
  end

  def compact_amount(value)
    return "—" if value.nil?

    value = value.to_f

    if value.abs >= 1_000_000
      "#{format("%.1f", value / 1_000_000.0).tr(".", ",").sub(",0", "")} млн"
    elsif value.abs >= 1_000
      "#{(value / 1_000).round} тыс"
    else
      value.round.to_s
    end
  end
end
