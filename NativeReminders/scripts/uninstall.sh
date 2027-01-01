#!/bin/bash
set -euo pipefail
# User reminder data and list ownership records are intentionally retained for reconnection.
USER_HOME="${REMINDERS_INSTALL_HOME:-${HOME:?HOME is not set}}"
case "${1:-}" in
    chrome)
        HOST_RELATIVE_DIR='Google/Chrome/NativeMessagingHosts'
        HOST_NAME='com.ignavum.anti_webclass.reminders.chrome'
        APP_NAME='ANTI-WebClass Reminders Google Chrome.app'
        ;;
    dia)
        HOST_RELATIVE_DIR='Google/Chrome/NativeMessagingHosts'
        HOST_NAME='com.ignavum.anti_webclass.reminders.dia'
        APP_NAME='ANTI-WebClass Reminders Dia.app'
        ;;
    firefox)
        HOST_RELATIVE_DIR='Mozilla/NativeMessagingHosts'
        HOST_NAME='com.ignavum.anti_webclass.reminders.firefox'
        APP_NAME='ANTI-WebClass Reminders Firefox.app'
        ;;
    *) echo 'Usage: bash NativeReminders/scripts/uninstall.sh <chrome|dia|firefox>' >&2; exit 1 ;;
esac
rm -f "$USER_HOME/Library/Application Support/$HOST_RELATIVE_DIR/$HOST_NAME.json"
case "${1:-}" in
    chrome) rm -f "$USER_HOME/Library/Application Support/$HOST_RELATIVE_DIR/com.ignavum.anti_webclass.reminders.json" ;;
    dia) rm -f "$USER_HOME/Library/Application Support/Dia/NativeMessagingHosts/$HOST_NAME.json" \
        "$USER_HOME/Library/Application Support/Dia/NativeMessagingHosts/com.ignavum.anti_webclass.reminders.json" ;;
    firefox) ;;
esac
rm -rf "$USER_HOME/Applications/$APP_NAME"
echo 'Selected native host removed. Existing reminders and other browser hosts were retained.'
