"""Pick a Linux desktop application for a file passed by XP Explorer."""

import sys

import gi

gi.require_version('Gtk', '3.0')
from gi.repository import Gio, GLib, Gtk, Pango


def candidates(content_type):
    matching = Gio.AppInfo.get_all_for_type(content_type)
    if content_type != 'text/plain' and Gio.content_type_is_a(content_type, 'text/plain'):
        matching += Gio.AppInfo.get_all_for_type('text/plain')
    other = sorted(Gio.AppInfo.get_all(), key=lambda app: app.get_display_name().casefold())
    seen = set()
    for app in matching + other:
        desktop_id = app.get_id()
        if (not desktop_id or desktop_id in seen or desktop_id.startswith('wine-') or
                not app.should_show() or not (app.supports_files() or app.supports_uris())):
            continue
        seen.add(desktop_id)
        yield app


def choose(file, content_type):
    dialog = Gtk.Dialog(title='用 Linux 应用打开', modal=True,
                        window_position=Gtk.WindowPosition.CENTER)
    dialog.add_button('取消', Gtk.ResponseType.CANCEL)
    dialog.add_button('打开', Gtk.ResponseType.OK)
    dialog.set_default_size(460, 380)
    dialog.set_default_response(Gtk.ResponseType.OK)
    dialog.set_response_sensitive(Gtk.ResponseType.OK, False)

    model = Gtk.ListStore(Gio.Icon, str, object)
    for app in candidates(content_type):
        icon = app.get_icon() or Gio.ThemedIcon.new('application-x-executable')
        model.append([icon, app.get_display_name(), app])
    view = Gtk.TreeView(model=model, headers_visible=False, search_column=1)
    column = Gtk.TreeViewColumn()
    icon = Gtk.CellRendererPixbuf(xpad=8)
    label = Gtk.CellRendererText()
    column.pack_start(icon, False)
    column.add_attribute(icon, 'gicon', 0)
    column.pack_start(label, True)
    column.add_attribute(label, 'text', 1)
    view.append_column(column)
    selection = view.get_selection()
    selection.connect('changed', lambda s: dialog.set_response_sensitive(Gtk.ResponseType.OK, s.count_selected_rows() > 0))
    view.connect('row-activated', lambda *_: dialog.response(Gtk.ResponseType.OK))

    area = dialog.get_content_area()
    area.set_border_width(12)
    area.set_spacing(10)
    name = Gtk.Label(label=file.get_basename(), xalign=0, selectable=True)
    name.set_ellipsize(Pango.EllipsizeMode.END)
    area.pack_start(name, False, False, 0)
    scroll = Gtk.ScrolledWindow()
    scroll.set_shadow_type(Gtk.ShadowType.IN)
    scroll.add(view)
    area.pack_start(scroll, True, True, 0)
    dialog.show_all()
    view.grab_focus()
    try:
        if dialog.run() == Gtk.ResponseType.OK:
            _, row = selection.get_selected()
            if row is not None:
                context = dialog.get_display().get_app_launch_context()
                model[row][2].launch([file], context)
    finally:
        dialog.destroy()


def main(path):
    file = Gio.File.new_for_path(path)
    try:
        info = file.query_info('standard::content-type', Gio.FileQueryInfoFlags.NONE, None)
        choose(file, info.get_content_type() or 'application/octet-stream')
        return 0
    except GLib.Error as error:
        dialog = Gtk.MessageDialog(message_type=Gtk.MessageType.ERROR,
                                   buttons=Gtk.ButtonsType.CLOSE, text='无法打开文件')
        dialog.format_secondary_text(error.message)
        dialog.run()
        dialog.destroy()
        return 1


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('用法：win4wine-open-with 文件')
    raise SystemExit(main(sys.argv[1]))
