module TradingScheduleHelper
  def trading_status_badge(status)
    return tag.span("Нет данных о расписании", class: "rounded-full bg-slate-100 px-2.5 py-1 text-[11px] font-medium text-slate-500") unless status&.available?

    open = status.open?
    classes = if open
      "bg-emerald-50 text-emerald-700 ring-1 ring-inset ring-emerald-600/20"
    else
      "bg-slate-100 text-slate-600 ring-1 ring-inset ring-slate-500/20"
    end
    dot = open ? "bg-emerald-500" : "bg-slate-400"

    tag.span(
      safe_join([
        tag.span("", class: "h-1.5 w-1.5 rounded-full #{dot}"),
        tag.span(open ? "Торги открыты" : "Торги закрыты")
      ]),
      class: "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] font-medium #{classes}"
    )
  end

  def trading_status_inline(status)
    return unless status&.available?

    open = status.open?
    dot = open ? "bg-emerald-500" : "bg-slate-400"
    text = if open
      status.current&.time_till ? "открыто до #{status.current.time_till.strftime("%H:%M")}" : "открыто"
    else
      "закрыто"
    end
    color = open ? "text-emerald-700" : "text-slate-500"

    tag.span(
      safe_join([
        tag.span("", class: "h-1.5 w-1.5 rounded-full #{dot}"),
        tag.span(text)
      ]),
      class: "inline-flex items-center gap-1 text-[11px] font-medium #{color}",
      title: trading_status_detail(status)
    )
  end

  def trading_status_detail(status)
    return "Расписание торгов недоступно" unless status&.available?

    if status.open?
      current = status.current
      detail = current.title.presence || current.type
      detail += " · до #{current.time_till.strftime("%H:%M")}" if current.time_till
      detail
    elsif status.next_session
      next_session = status.next_session
      "Следующая сессия: #{next_session.time_from.strftime("%d.%m в %H:%M")}"
    else
      "Ближайшая сессия не назначена"
    end
  end

  def trading_session_label(session)
    session.title.presence || session.type
  end
end
