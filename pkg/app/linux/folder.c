// The desktop's own folder dialog, through its portal. Every Linux desktop has the portal, while programs
// such as zenity are often missing. One dialog at a time, and only the window's thread calls this.
#include <dbus/dbus.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static DBusConnection *bus;
static char request[256];

void hades_folder_stop(void) {
    if (!bus) return;
    // The portal closes a dialog when the program that asked for it leaves the bus.
    dbus_connection_close(bus);
    dbus_connection_unref(bus);
    bus = NULL;
}

static void option(DBusMessageIter *all, const char *key, int type, const char *sign, const void *value) {
    DBusMessageIter pair, held;
    dbus_message_iter_open_container(all, DBUS_TYPE_DICT_ENTRY, NULL, &pair);
    dbus_message_iter_append_basic(&pair, DBUS_TYPE_STRING, &key);
    dbus_message_iter_open_container(&pair, DBUS_TYPE_VARIANT, sign, &held);
    dbus_message_iter_append_basic(&held, type, value);
    dbus_message_iter_close_container(&pair, &held);
    dbus_message_iter_close_container(all, &pair);
}

// 1 if the dialog was asked for, 0 if this desktop has none.
int32_t hades_folder_start(void) {
    hades_folder_stop();
    bus = dbus_bus_get_private(DBUS_BUS_SESSION, NULL);
    if (!bus) return 0;
    dbus_connection_set_exit_on_disconnect(bus, FALSE);

    // The answer is a signal of an object whose name is known beforehand, so it cannot be missed.
    char me[128];
    snprintf(me, sizeof me, "%s", dbus_bus_get_unique_name(bus) + 1);
    for (char *c = me; *c; c++) if (*c == '.') *c = '_';
    snprintf(request, sizeof request, "/org/freedesktop/portal/desktop/request/%s/hades", me);
    char rule[512];
    snprintf(rule, sizeof rule, "type='signal',sender='org.freedesktop.portal.Desktop',"
             "interface='org.freedesktop.portal.Request',member='Response',path='%s'", request);
    dbus_bus_add_match(bus, rule, NULL);

    DBusMessage *ask = dbus_message_new_method_call("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop",
                                                    "org.freedesktop.portal.FileChooser", "OpenFile");
    if (!ask) { hades_folder_stop(); return 0; }
    const char *parent = "", *title = "Open a project", *token = "hades", *accept = "Open";
    dbus_bool_t yes = TRUE;
    DBusMessageIter args, options;
    dbus_message_iter_init_append(ask, &args);
    dbus_message_iter_append_basic(&args, DBUS_TYPE_STRING, &parent);
    dbus_message_iter_append_basic(&args, DBUS_TYPE_STRING, &title);
    dbus_message_iter_open_container(&args, DBUS_TYPE_ARRAY, "{sv}", &options);
    option(&options, "handle_token", DBUS_TYPE_STRING, "s", &token);
    option(&options, "accept_label", DBUS_TYPE_STRING, "s", &accept);
    option(&options, "directory", DBUS_TYPE_BOOLEAN, "b", &yes);
    dbus_message_iter_close_container(&args, &options);
    dbus_bool_t sent = dbus_connection_send(bus, ask, NULL);
    dbus_message_unref(ask);
    if (!sent) { hades_folder_stop(); return 0; }
    dbus_connection_flush(bus);
    return 1;
}

static int hex(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    c |= 32;
    return c >= 'a' && c <= 'f' ? c - 'a' + 10 : -1;
}

// The path of a `file://` address. 0 if it is none, or does not fit.
static int32_t path_of(const char *uri, uint8_t *out, uint64_t room) {
    if (strncmp(uri, "file:///", 8)) return 0;
    uint64_t n = 0;
    for (const char *c = uri + 7; *c; c++) {
        uint8_t b = (uint8_t)*c;
        if (*c == '%') {
            int high = hex(c[1]), low = high < 0 ? -1 : hex(c[2]);
            if (low < 0) return 0;
            b = (uint8_t)(high * 16 + low);
            c += 2;
        }
        if (!b || n >= room) return 0;
        out[n++] = b;
    }
    return (int32_t)n;
}

static int32_t answer(DBusMessage *m, uint8_t *out, uint64_t room) {
    DBusMessageIter args, all, pair, held, list;
    dbus_uint32_t code = 2;
    if (!dbus_message_has_signature(m, "ua{sv}") || !dbus_message_iter_init(m, &args)) return -2;
    dbus_message_iter_get_basic(&args, &code);
    if (code == 1) return -1;
    if (code != 0) return -2;
    dbus_message_iter_next(&args);
    for (dbus_message_iter_recurse(&args, &all); dbus_message_iter_get_arg_type(&all) == DBUS_TYPE_DICT_ENTRY; dbus_message_iter_next(&all)) {
        const char *key, *uri;
        dbus_message_iter_recurse(&all, &pair);
        dbus_message_iter_get_basic(&pair, &key);
        dbus_message_iter_next(&pair);
        dbus_message_iter_recurse(&pair, &held);
        if (strcmp(key, "uris") || dbus_message_iter_get_arg_type(&held) != DBUS_TYPE_ARRAY
            || dbus_message_iter_get_element_type(&held) != DBUS_TYPE_STRING) continue;
        dbus_message_iter_recurse(&held, &list);
        if (dbus_message_iter_get_arg_type(&list) != DBUS_TYPE_STRING) return -2;
        dbus_message_iter_get_basic(&list, &uri);
        int32_t n = path_of(uri, out, room);
        return n > 0 ? n : -2;
    }
    return -2;
}

// 0 while the person has not answered, the length of the path in `out`, -1 for Cancel, -2 if there is no dialog.
// Never waits.
int32_t hades_folder_poll(uint8_t *out, uint64_t room) {
    if (!bus) return -2;
    if (!dbus_connection_read_write(bus, 0)) { hades_folder_stop(); return -2; }
    int32_t result = 0;
    for (DBusMessage *m; !result && (m = dbus_connection_pop_message(bus)); dbus_message_unref(m)) {
        if (dbus_message_get_type(m) == DBUS_MESSAGE_TYPE_ERROR) result = -2;
        else if (dbus_message_is_signal(m, "org.freedesktop.portal.Request", "Response") && dbus_message_has_path(m, request))
            result = answer(m, out, room);
    }
    if (result) hades_folder_stop();
    return result;
}
