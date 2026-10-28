#!/usr/bin/env python3
"""A stand-in for AccountsService on the session bus, for tst_account.qml (never the system bus).

It answers the calls Zynith's Account makes the way accountsservice 23.13 does: FindUserById for this user only,
GetAll on the user, SetRealName (refusing ':' ',' and line breaks, as usermod -c would), SetIconFile (copying the
file into its own icons directory, refusing anything over 1 MiB, "" removing it), PropertiesChanged and Changed
after each change. Behaviour switches, set in a control file the test writes:
    deny      every change fails with PermissionDenied (as a refused or cancelled polkit check does)
    delay=MS  each change answers after MS milliseconds (rapid edits pile up behind it)
    ignore    a change is accepted but not kept (the read-back must catch it)
Every Set* call is appended to calls.log, so the test can count what was actually sent.
"""
import os
import shutil
import sys

from gi.repository import Gio, GLib

STATE = sys.argv[1]
UID = os.getuid()
USER_PATH = f"/org/freedesktop/Accounts/User{UID}"
ICONS = os.path.join(STATE, "icons")
os.makedirs(ICONS, exist_ok=True)

XML = """
<node>
  <interface name="org.freedesktop.Accounts">
    <method name="FindUserById"><arg type="x" direction="in"/><arg type="o" direction="out"/></method>
  </interface>
  <interface name="org.freedesktop.Accounts.User">
    <method name="SetRealName"><arg type="s" direction="in"/></method>
    <method name="SetIconFile"><arg type="s" direction="in"/></method>
    <signal name="Changed"/>
    <property name="Uid" type="t" access="read"/>
    <property name="UserName" type="s" access="read"/>
    <property name="RealName" type="s" access="read"/>
    <property name="IconFile" type="s" access="read"/>
  </interface>
</node>
"""
node = Gio.DBusNodeInfo.new_for_xml(XML)
props = {"Uid": UID, "UserName": "tester", "RealName": "Test Person", "IconFile": ""}
conn = None


def flags():
    try:
        with open(os.path.join(STATE, "control")) as f:
            return f.read().split()
    except OSError:
        return []


def log(line):
    with open(os.path.join(STATE, "calls.log"), "a") as f:
        f.write(line + "\n")


def variant(name):
    return GLib.Variant("t" if name == "Uid" else "s", props[name])


def changed(names):
    conn.emit_signal(None, USER_PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged",
                     GLib.Variant("(sa{sv}as)", ("org.freedesktop.Accounts.User",
                                                 {n: variant(n) for n in names}, [])))
    conn.emit_signal(None, USER_PATH, "org.freedesktop.Accounts.User", "Changed", None)


def set_real_name(inv, name):
    if any(c in name for c in ":,\n"):
        inv.return_dbus_error("org.freedesktop.Accounts.Error.Failed", "contains invalid characters")
        return
    if "ignore" not in flags():
        props["RealName"] = name
        changed(["RealName"])
    inv.return_value(None)


def set_icon_file(inv, path):
    dest = os.path.join(ICONS, props["UserName"])
    if path == "":
        if os.path.exists(dest):
            os.remove(dest)
        props["IconFile"] = ""
        changed(["IconFile"])
        inv.return_value(None)
        return
    try:
        st = os.stat(path)
    except OSError as e:
        inv.return_dbus_error("org.freedesktop.Accounts.Error.Failed", str(e))
        return
    if st.st_size > 1048576:
        inv.return_dbus_error("org.freedesktop.Accounts.Error.Failed", f"file '{path}' is too large to be used as an icon")
        return
    if "ignore" not in flags():
        shutil.copyfile(path, dest + ".tmp")
        os.replace(dest + ".tmp", dest)
        props["IconFile"] = dest
        changed(["IconFile"])
    inv.return_value(None)


def method(conn_, sender, path, iface, name, params, inv):
    if iface == "org.freedesktop.Accounts" and name == "FindUserById":
        if params.unpack()[0] != UID:
            inv.return_dbus_error("org.freedesktop.Accounts.Error.Failed", "Failed to look up user")
        else:
            inv.return_value(GLib.Variant("(o)", (USER_PATH,)))
        return
    arg = params.unpack()[0]
    log(f"{name} {arg}")
    f = flags()
    if "deny" in f:
        inv.return_dbus_error("org.freedesktop.Accounts.Error.PermissionDenied", "Not authorized")
        return
    delay = next((int(x.split("=")[1]) for x in f if x.startswith("delay=")), 0)
    act = (lambda: set_real_name(inv, arg)) if name == "SetRealName" else (lambda: set_icon_file(inv, arg))
    if delay:
        GLib.timeout_add(delay, lambda: (act(), False)[1])
    else:
        act()


def get_property(conn_, sender, path, iface, name):
    return variant(name)


def acquired(c, name):
    global conn
    conn = c
    c.register_object("/org/freedesktop/Accounts", node.interfaces[0], method, None, None)
    c.register_object(USER_PATH, node.interfaces[1], method, get_property, None)


Gio.bus_own_name(Gio.BusType.SESSION, "org.freedesktop.Accounts", Gio.BusNameOwnerFlags.NONE, acquired,
                 lambda *a: open(os.path.join(STATE, "ready"), "w").close(), lambda *a: sys.exit(1))
GLib.MainLoop().run()
