#!/bin/sh
dev=$(upower -e | grep -m1 'battery')
if [ -z "$dev" ]; then
    echo ""
    exit 0
fi

upower -i "$dev" | awk -F: '
/state:/ {
    gsub(/^[ \t]+|[ \t]+$/, "", $2)
    state = $2
}
/time to empty:/ {
    split($2, a, " ")
    val = a[1] + 0
    unit = a[2]
    if (unit ~ /^hour/) {
        h = int(val)
        m = int((val - h) * 60)
        time_left = h "h " m "m"
    } else {
        time_left = int(val) "m"
    }
}
/time to full:/ {
    split($2, a, " ")
    val = a[1] + 0
    unit = a[2]
    if (unit ~ /^hour/) {
        h = int(val)
        m = int((val - h) * 60)
        time_full = h "h " m "m"
    } else {
        time_full = int(val) "m"
    }
}
END {
    if (state == "discharging" && time_left != "") {
        print time_left
    } else if (state == "charging" && time_full != "") {
        print "⚡ " time_full
    } else if (state == "fully-charged" || state == "full") {
        print "Full"
    } else {
        print ""
    }
}'
