#!/usr/bin/python3
"""Run by PAM (pam_exec) as root, only after Howdy has recognised a face in a polkit prompt.

It asks the user's own shell (the polkit dialog) whether to allow the action and waits for the
answer. Exit 0 = the dialog said "allow". Anything else (no shell, no socket, "decline", a
timeout) exits 1, which the PAM stack ignores, so the password prompt follows as usual.
"""
import os
import pwd
import socket
import stat
import sys
import syslog

TIMEOUT = 60


def log(text):
    syslog.openlog("quickshell-polkit")
    syslog.syslog(text)


def main():
    user = os.environ.get("PAM_USER", "")
    try:
        entry = pwd.getpwnam(user)
    except KeyError:
        return 1
    path = "/run/quickshell-polkit/%d.sock" % entry.pw_uid
    try:
        info = os.lstat(path)
    except OSError:
        log("no shell is listening for %s" % user)
        return 1
    # only a socket the user themself made: never another account's, never a plain file or a link
    if not stat.S_ISSOCK(info.st_mode) or info.st_uid != entry.pw_uid:
        log("refusing %s: not the user's own socket" % path)
        return 1
    try:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(TIMEOUT)
        s.connect(path)
        s.sendall(b"matched\n")
        reply = s.recv(64)
    except OSError as err:
        log("could not ask the shell: %s" % err)
        return 1
    return 0 if reply.strip() == b"allow" else 1


sys.exit(main())
