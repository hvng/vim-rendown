#!/bin/sh
cd "$(dirname "$0")/.."
status=0
for setup in test/screen/*.vim; do
    name=${setup%.vim}
    actual=$(test/dump.sh test/sample.md "$setup")
    if [ -n "$UPDATE" ]; then
        printf '%s\n' "$actual" > "$name.expected"
        echo "updated $name"
    elif printf '%s\n' "$actual" | diff -u "$name.expected" - > /dev/null; then
        echo "ok   $name"
    else
        echo "FAIL $name"
        printf '%s\n' "$actual" | diff -u "$name.expected" -
        status=1
    fi
done
exit $status
