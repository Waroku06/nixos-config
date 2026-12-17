"""Let XP and labwc release the seat while logind can still service requests."""

import os
import signal
import sys

from gi.repository import Gio, GLib, GLibUnix

LOGIN = 'org.freedesktop.login1'
PATH = '/org/freedesktop/login1'
MANAGER = LOGIN + '.Manager'


def terminate(fd):
    try:
        signal.pidfd_send_signal(fd, signal.SIGTERM)
    except ProcessLookupError:
        pass
    return GLib.SOURCE_REMOVE


def watch(bus, supervisor, compositor):
    loop = GLib.MainLoop()
    stopping = False

    def finished(*_):
        if stopping:
            print('XP-Shell: labwc exited before system shutdown', flush=True)
        loop.quit()
        return GLib.SOURCE_REMOVE

    def prepare(_bus, _sender, _path, _interface, _name, params):
        nonlocal stopping
        if stopping or not params.unpack()[0]:
            return
        stopping = True
        print('XP-Shell: closing the session before system shutdown', flush=True)
        # labwc -S exits when its supervisor exits. Allow the supervisor's
        # three-second cleanup, but also cover its power-off splash wait.
        GLib.timeout_add(3500, terminate, compositor)
        GLib.timeout_add(4500, loop.quit)
        terminate(supervisor)

    GLibUnix.fd_add_full(GLib.PRIORITY_DEFAULT, compositor, GLib.IOCondition.IN, finished)
    bus.signal_subscribe(LOGIN, MANAGER, 'PrepareForShutdown', PATH, None,
                         Gio.DBusSignalFlags.NONE, prepare)
    # Keep the returned FD list alive until labwc exits or the deadline expires.
    _, lock = bus.call_with_unix_fd_list_sync(
        LOGIN, PATH, MANAGER, 'Inhibit',
        GLib.Variant('(ssss)', ('shutdown', 'XP-Shell', 'Release Wayland seat', 'delay')),
        GLib.VariantType.new('(h)'), Gio.DBusCallFlags.NONE, 2000, None, None)
    loop.run()
    del lock


if __name__ == '__main__':
    # Pin both processes before connecting to the bus. Never signal a reused PID.
    supervisor = os.pidfd_open(int(sys.argv[1]))
    compositor = os.pidfd_open(int(sys.argv[2]))
    watch(Gio.bus_get_sync(Gio.BusType.SYSTEM), supervisor, compositor)
