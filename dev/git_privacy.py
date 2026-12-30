#!/usr/bin/env python3
"""Standalone Git pre-push hook. Never log the identities being checked."""

import re
import subprocess
import sys


def git(*args):
    return subprocess.check_output(["git", *args], stderr=subprocess.DEVNULL).decode("utf-8", "replace")


def public(name, address):
    domain = "@users.noreply.github.com"
    if (name, address) == ("GitHub", "noreply@github.com"):
        return True
    if not address.endswith(domain):
        return False
    login = re.sub(r"^\d+\+", "", address[:-len(domain)])
    return bool(login) and name.casefold() == login.casefold()


def check(updates, remote):
    tips = set()
    errors = set()
    for line in updates:
        _, oid, _, _ = line.split()
        if not oid.strip("0"):  # deletion
            continue
        while git("cat-file", "-t", oid).strip() == "tag":
            headers = git("cat-file", "tag", oid).split("\n\n", 1)[0]
            who = re.search(r"^tagger (.+) <([^<>]+)> ", headers, re.M)
            if not who or not public(*who.groups()):
                errors.add((oid[:12], "tagger"))
            oid = headers.splitlines()[0].split()[1]
        tips.add(oid)
    if tips:
        history = git("log", "--format=%H%x00%an%x00%ae%x00%cn%x00%ce", *tips,
                      "--not", "--remotes=" + remote, "--")
        for line in history.splitlines():
            oid, author, email, committer, contact = line.split("\0")
            for role, name, address in (("author", author, email), ("committer", committer, contact)):
                if not public(name, address):
                    errors.add((oid[:12], role))
    return sorted(errors)


if __name__ == "__main__":
    try:
        problems = check(sys.stdin, sys.argv[1])
    except (ValueError, IndexError, subprocess.CalledProcessError):
        sys.exit("Push blocked. Could not verify new Git identities.")
    for key, role in problems:
        print(f"Push blocked. Check {role} on {key}. Use your GitHub login and no-reply address.", file=sys.stderr)
    sys.exit(bool(problems))
