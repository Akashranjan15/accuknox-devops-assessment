#!/usr/bin/env bash

SRVPORT=4499
RSPFILE=response

rm -f $RSPFILE
mkfifo $RSPFILE

get_api() {
    IFS= read -r line || return 1
    echo "$line"

    while IFS= read -r line; do
        if [[ -z "$line" || "$line" == $'\r' ]]; then
            return 0
        fi
    done

    return 1
}

handleRequest() {
    get_api
    local body
    body="<pre>$(fortune | cowsay)</pre>"

    {
        printf 'HTTP/1.1 200 OK\r\n'
        printf 'Content-Type: text/html; charset=utf-8\r\n'
        printf 'Content-Length: %s\r\n' "$(printf '%s' "$body" | wc -c)"
        printf 'Connection: close\r\n'
        printf '\r\n'
        printf '%s' "$body"
    } > "$RSPFILE"
}

prerequisites() {
	command -v cowsay >/dev/null 2>&1 &&
	command -v fortune >/dev/null 2>&1 || 
		{ 
			echo "Install prerequisites."
			exit 1
		}
}

main() {
	prerequisites
	echo "Wisdom served on port=$SRVPORT..."

	while [ 1 ]; do
		cat $RSPFILE | nc -lN $SRVPORT | handleRequest
		sleep 0.01
	done
}

main
