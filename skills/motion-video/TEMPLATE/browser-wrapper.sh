#!/bin/bash
exec /opt/brave.com/brave/brave --no-first-run --no-default-browser-check --disable-session-crashed-bubble --hide-crash-restore-bubble --disable-features=ChromeWelcomeScreen "$@"
