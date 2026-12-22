# Optional Linux context for local-footer.sh. Cache expensive checks across redraws.
cpu_sensor() {
  local path name
  for path in /sys/class/hwmon/hwmon*/name; do
    read -r name <"$path" || continue
    case $name in
      coretemp|k10temp|zenpower)
        sensor=${path%/*}/temp1_input
        return ;;
    esac
  done
}

git_summary() {
  local header changes name
  # Bound work on large trees and avoid optional index writes.
  local status
  status=$(GIT_OPTIONAL_LOCKS=0 timeout 0.6 git -C "$1" -c core.fsmonitor=false \
    status --porcelain=v1 --branch --ignore-submodules=all -unormal) || return
  header=${status%%$'\n'*}
  name=${header#\#\# }
  name=${name%%...*}
  name=${name#No commits yet on }
  name=${name#Initial commit on }
  [[ $name == 'HEAD (no branch)' ]] && name=$(git -C "$1" rev-parse --short HEAD)
  [[ $header != "$status" ]] && changes='*'
  printf '%s%s' "${name:0:24}" "$changes"
}

local_info() {
  local dir temp entry virtual=$venv docker_ctx='' kubeconfig=''
  [[ $pid =~ ^[1-9][0-9]*$ ]] || return
  dir=$(readlink "/proc/$pid/cwd")
  if [[ $flags == *g* && -n $dir ]]; then
    if [[ $dir != "$git_dir" ]] || ((SECONDS >= git_next)); then
      git_dir=$dir git_next=$((SECONDS + 10))
      branch=$(git_summary "$dir")
    fi
    [[ -n $branch ]] && extra "$AQUA" "git:$branch"
  fi
  if [[ $flags == *c* ]]; then
    # /proc exposes the environment at exec time. Shell hooks can override it.
    while IFS= read -r -d '' entry; do
      case $entry in
        VIRTUAL_ENV=*) virtual=${virtual:-${entry#*=}} ;;
        DOCKER_CONTEXT=*) docker_ctx=${entry#*=} ;;
        KUBECONFIG=*) kubeconfig=${entry#*=} ;;
      esac
    done <"/proc/$pid/environ"
    [[ -n $virtual && $virtual != - ]] && extra "$BLUE" "py:${virtual##*/}"
    if [[ $kubeconfig != "$last_config" || -z $context_next ]] || ((SECONDS >= context_next)); then
      context_next=$((SECONDS + 60)) last_config=$kubeconfig
      kube='' docker_default=''
      if command -v kubectl >/dev/null; then
        kube=$(KUBECONFIG="$kubeconfig" timeout 0.5 kubectl config current-context) || kube=''
      fi
      if [[ -f $HOME/.docker/config.json ]] && command -v docker >/dev/null; then
        docker_default=$(timeout 0.5 docker context show) || docker_default=''
      fi
    fi
    docker_ctx=${docker_ctx:-$docker_default}
    [[ -n $kube ]] && extra "$BLUE" "k8s:$kube"
    [[ -n $docker_ctx && $docker_ctx != default ]] && extra "$AQUA" "docker:$docker_ctx"
  fi
  if [[ $flags == *t* && -r $sensor ]] && read -r temp <"$sensor" && [[ $temp =~ ^[0-9]+$ ]]; then
    temp=$((temp / 1000))
    extra "$(level "$temp")" "CPU ${temp}C"
  fi
}
