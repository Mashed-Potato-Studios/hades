# A stand-in for the desktop's portal: answers what its argument says.
import sys, gi
from gi.repository import Gio, GLib
kind = sys.argv[1]
xml = '<node><interface name="org.freedesktop.portal.FileChooser"><method name="OpenFile"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="a{sv}" direction="in"/><arg type="o" direction="out"/></method></interface></node>'
def call(c, who, path, iface, m, args, inv):
    p, t, o = args.unpack(); assert o["directory"] is True
    req = "/org/freedesktop/portal/desktop/request/%s/%s" % (who[1:].replace(".", "_"), o["handle_token"])
    if kind == "error": return inv.return_dbus_error("org.freedesktop.DBus.Error.Failed", "no")
    code, res = {"ok": (0, {"uris": GLib.Variant("as", ["file:///home/pat/my%20caf%C3%A9"])}), "cancel": (1, {}), "empty": (0, {"uris": GLib.Variant("as", [])}), "web": (0, {"uris": GLib.Variant("as", ["https://x/"])}), "wrong": (0, {"uris": GLib.Variant("s", "x")})}[kind]
    c.emit_signal(who, "/org/freedesktop/portal/desktop/request/x/hades", "org.freedesktop.portal.Request", "Response", GLib.Variant("(ua{sv})", (1, {})))
    c.emit_signal(who, req, "org.freedesktop.portal.Request", "Response", GLib.Variant("(ua{sv})", (code, res)))
    inv.return_value(GLib.Variant("(o)", (req,)))
Gio.bus_own_name(Gio.BusType.SESSION, "org.freedesktop.portal.Desktop", 0, lambda c, n: c.register_object("/org/freedesktop/portal/desktop", Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0], call, None, None), None, None)
GLib.timeout_add_seconds(4, sys.exit); GLib.MainLoop().run()
