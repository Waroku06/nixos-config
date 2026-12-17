"""Run under dbus-run-session with disposable processes, never the desktop."""

import os
import select
import signal
import subprocess
import sys
import time

from gi.repository import Gio, GLib

# Redirect the helper's system bus to the private test bus.
os.environ['DBUS_SYSTEM_BUS_ADDRESS'] = os.environ['DBUS_SESSION_BUS_ADDRESS']
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
login = 'org.freedesktop.login1'
path = '/org/freedesktop/login1'
interface = login + '.Manager'
reply = bus.call_sync(
    'org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus',
    'RequestName', GLib.Variant('(su)', (login, 4)), None, 0, 2000, None)
assert reply.unpack() == (1,)
info = Gio.DBusNodeInfo.new_for_xml(
    f'<node><interface name="{interface}"><method name="Inhibit">'
    + '<arg type="s" direction="in"/>' * 4
    + '<arg type="h" direction="out"/></method></interface></node>')


def inhibit(conn, sender, obj, iface, method, args, invocation):
    global acquired
    what, who, why, mode = args.unpack()
    assert (what, mode) == ('shutdown', 'delay')
    fds = Gio.UnixFDList.new()
    fds.append(writer)
    os.close(writer)
    invocation.return_value_with_unix_fd_list(GLib.Variant('(h)', (0,)), fds)
    acquired = True


def prepare(value):
    bus.emit_signal(None, path, interface, 'PrepareForShutdown', GLib.Variant('(b)', (value,)))


bus.register_object(path, info.interfaces[0], inhibit)
for case in ('logout', 'normal', 'fallback', 'stuck'):
    acquired = False
    reader, writer = os.pipe()
    supervisor = subprocess.Popen(['sleep', '20'])
    command = ['bash', '-c', "trap '' TERM; exec sleep 20"] if case == 'stuck' else ['sleep', '20']
    labwc = subprocess.Popen(command)
    watcher = subprocess.Popen([sys.executable, sys.argv[1], str(supervisor.pid), str(labwc.pid)])
    try:
        deadline = time.monotonic() + 5
        while not acquired:
            assert time.monotonic() < deadline and watcher.poll() is None
            GLib.MainContext.default().iteration(False)
            time.sleep(.01)
        prepare(False)
        time.sleep(.1)
        assert supervisor.poll() is None and labwc.poll() is None
        assert not select.select([reader], [], [], 0)[0]
        start = time.monotonic()
        if case != 'logout':
            prepare(True)
            prepare(True)
            assert supervisor.wait(timeout=2) == -signal.SIGTERM
            assert labwc.poll() is None
        if case in ('logout', 'normal'):
            labwc.terminate()
        assert watcher.wait(timeout=6) == 0
        elapsed = time.monotonic() - start
        assert os.read(reader, 1) == b''  # last copy of the inhibitor FD closed
        if case in ('logout', 'normal'):
            assert elapsed < 3
        if case == 'logout':
            assert supervisor.poll() is None
        if case == 'fallback':
            assert labwc.wait(timeout=1) == -signal.SIGTERM and elapsed >= 3.4
        if case == 'stuck':
            assert labwc.poll() is None and elapsed >= 4.4
        print(f'{case} passed in {elapsed:.2f}s', flush=True)
    finally:
        for child in (labwc, supervisor, watcher):
            child.kill()
            child.wait()
        os.close(reader)
