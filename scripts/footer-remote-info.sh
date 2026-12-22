# SSH extras. A configured socket must already exist. The failing proxy
# prevents OpenSSH from opening a new network connection if the master exits.
remote_sample() {
  [[ $socket == /* && -S $socket && -O $socket ]] || return 1
  timeout 2 ssh -F /dev/null -S "$socket" -o BatchMode=yes -o ProxyCommand=false \
    -T localhost 'LC_ALL=C sh -s' <<'REMOTE'
read cpu u n s i w irq soft steal rest </proc/stat || exit 1
read up rest </proc/uptime || exit 1
mem=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {if(t && a) print int(100*(t-a)/t)}' /proc/meminfo)
disk=$(df -P / | awk 'NR==2 {sub(/%$/, "", $5); print $5}')
echo "$((u+n+s+i+w+irq+soft+steal)) $((i+w)) $mem $disk ${up%%.*}"
REMOTE
}

remote_info() {
  local sample total idle mem disk up cpu
  if [[ $socket != "$last_socket" || $sp != "$sample_pid" ]]; then
    last_socket=$socket sample_pid=$sp sample_next=0 old_total='' summary=''
  fi
  [[ $socket != - && -n $socket && -n $auth_time ]] || return
  if ((SECONDS >= sample_next)); then
    sample_next=$((SECONDS + 30)) summary=''
    if sample=$(remote_sample) && [[ $sample =~ ^[0-9]{1,16}\ [0-9]{1,16}\ [0-9]{1,3}\ [0-9]{1,3}\ [0-9]{1,12}$ ]]; then
      read -r total idle mem disk up <<<"$sample"
      if [[ -n $old_total ]] && ((total > old_total && idle >= old_idle)); then
        cpu=$((100 - 100 * (idle-old_idle) / (total-old_total)))
        summary="CPU $cpu% "
      fi
      old_total=$total old_idle=$idle
      summary+="RAM $mem% Disk $disk%"
      uptime_text=$(duration "$up")
    else
      old_total=''
    fi
  fi
  if [[ -n $summary ]]; then
    extra "$AQUA" "$summary"
    extra "$BLUE" "up $uptime_text"
  fi
}

latency_history() {
  local bars=▁▂▃▄▅▆▇█ index=0 limit
  for limit in 10 25 50 80 120 200 400; do
    ((ms < limit)) && break
    ((index++))
  done
  history+=${bars:index:1}
  ((${#history} > 8)) && history=${history: -8}
  seg o "$(sty "$BASE" "$color")" " $history"
}
