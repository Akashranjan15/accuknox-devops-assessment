#!/usr/bin/env bash

SRVPORT="${SRVPORT:-4499}"

get_api() {
    local line request_line
    IFS= read -r -t 5 request_line || return 1
    request_line="${request_line%$'\r'}"
    [[ -n "$request_line" ]] || return 1
    printf '%s\n' "$request_line" >&2

    while IFS= read -r -t 5 line; do
        if [[ -z "$line" || "$line" == $'\r' ]]; then
            return 0
        fi
    done

    return 1
}

escape_html() {
    local text="$1"
    shopt -u patsub_replacement 2>/dev/null || true
    text="${text//&/&amp;}"
    text="${text//</&lt;}"
    text="${text//>/&gt;}"
    printf '%s' "$text"
}

handleRequest() {
    get_api || return 0

    local raw_wisdom escaped_wisdom body content_length
    raw_wisdom="$(fortune | cowsay)" || return 1
    escaped_wisdom="$(escape_html "$raw_wisdom")"
    body="<pre>${escaped_wisdom}</pre>"
    content_length="$(printf '%s' "$body" | wc -c)"

    printf 'HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' \
        "$content_length" "$body"
}

prerequisites() {
	command -v cowsay >/dev/null 2>&1 &&
	command -v fortune >/dev/null 2>&1 &&
	command -v socat >/dev/null 2>&1 ||
		{
			echo "Install prerequisites."
			exit 1
		}
}

main() {
	cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
	prerequisites
	echo "Wisdom served on port=$SRVPORT..."
	exec socat "TCP-LISTEN:${SRVPORT},reuseaddr,fork,backlog=64" EXEC:"./wisecow.sh --handle"
}

if [[ "${1:-}" == "--handle" ]]; then
	handleRequest
else
	main
fi
