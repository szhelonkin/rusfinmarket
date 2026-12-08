module ApplicationHelper
  def nav_link(path, label, active: nil)
    active = current_page?(path) if active.nil?
    classes = if active
      "rounded-lg bg-slate-900 px-3 py-1.5 font-medium text-white"
    else
      "rounded-lg px-3 py-1.5 text-slate-600 transition hover:bg-slate-100 hover:text-slate-900"
    end

    link_to label, path, class: classes, "aria-current": (active ? "page" : nil)
  end
end
