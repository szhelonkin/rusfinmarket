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

  def option_quote_cells(quote)
    safe_join([
      tag.td(option_price(quote&.theoretical_price), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums"),
      tag.td(option_volatility(quote&.volatility), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums text-slate-500"),
      tag.td(option_price(quote&.bid), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums"),
      tag.td(option_price(quote&.offer), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums"),
      tag.td(option_integer(quote&.open_position), class: "whitespace-nowrap px-3 py-2 text-right tabular-nums")
    ])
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

  private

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
