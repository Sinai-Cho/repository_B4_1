#!/bin/bash
set -u
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 0007

LOG_DIR=/var/log/agent-app
LOG_FILE="$LOG_DIR/monitor.log"

warn() {
    echo "[WARNING] $*"
}

# Check application process
PID=$(pgrep -u agent-admin -f '(^|/)python3[[:space:]].*agent_app\.py([[:space:]]|$)' | head -n 1)
if [ -z "$PID" ]; then
    echo "[ERROR] Application process not found"
    exit 1
fi

# Check application port
if ! ss -H -ltn 'sport = :15034' | grep -q .; then
    echo "[ERROR] Port 15034 is not listening"
    exit 1
fi

# Check firewall
if ! sudo -n /usr/sbin/ufw status 2>/dev/null | grep -q '^Status: active'; then
    warn "UFW inactive or status unavailable"
fi

# Measure CPU usage over one second
cpu_sample() {
    awk '/^cpu / {
        print $2+$3+$4+$5+$6+$7+$8+$9, $5+$6
        exit
    }' /proc/stat
}

read -r TOTAL1 IDLE1 <<< "$(cpu_sample)"
sleep 1
read -r TOTAL2 IDLE2 <<< "$(cpu_sample)"

CPU=$(awk -v t="$((TOTAL2-TOTAL1))" -v i="$((IDLE2-IDLE1))" \
    'BEGIN {if (t>0) printf "%.2f", 100*(t-i)/t; else print "0.00"}')

# Measure memory and disk usage
MEM=$(free | awk '/^Mem:/ {printf "%.2f", 100*($2-$7)/$2}')
DISK=$(df -P / | awk 'NR==2 {gsub("%","",$5); print $5}')

# Threshold warnings
if awk -v v="$CPU" 'BEGIN {exit !(v>20)}'; then
    warn "CPU exceeds 20%"
fi
if awk -v v="$MEM" 'BEGIN {exit !(v>10)}'; then
    warn "Memory exceeds 10%"
fi
if [ "$DISK" -gt 80 ]; then
    warn "Disk exceeds 80%"
fi

# Lock log rotation and writing
exec 9>>"$LOG_DIR/monitor.lock" || exit 1
flock -n 9 || exit 0

LINE="[$(date '+%Y-%m-%d %H:%M:%S')] PID:$PID PROCESS:agent_app.py PORT:15034 CPU:${CPU}% MEM:${MEM}% DISK_USED:${DISK}%"

# Keep up to 10 log files
SIZE=0
if [ -f "$LOG_FILE" ]; then
    SIZE=$(stat -c %s "$LOG_FILE") || exit 1
fi

if [ "$((SIZE+${#LINE}+1))" -gt 10485760 ]; then
    rm -f "$LOG_FILE.9"
    for i in 8 7 6 5 4 3 2 1; do
        if [ -f "$LOG_FILE.$i" ]; then
            mv "$LOG_FILE.$i" "$LOG_FILE.$((i+1))" || exit 1
        fi
    done
    mv "$LOG_FILE" "$LOG_FILE.1" || exit 1
fi

printf '%s\n' "$LINE" >> "$LOG_FILE" || exit 1
echo "$LINE"
