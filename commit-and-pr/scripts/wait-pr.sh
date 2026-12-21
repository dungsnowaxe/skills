#!/usr/bin/env bash
# Wait until a pull request needs attention, then print a short summary.
# Listens for GitHub events with "gh event listen" and falls back to polling.
set -u

usage() {
  cat <<'EOF'
Usage: wait-pr.sh <pr-url|number|branch> [--head SHA] [--timeout DURATION] [--no-events]

Returns when a check fails or is cancelled, all checks finish, a review or a
non-bot comment arrives, the head moves, a conflict appears, the PR leaves the
open state, or the timeout passes. Prints a summary of the current state.

  --head SHA          Commit you expect the PR to be at, such as one you just
                      pushed. Waits briefly for GitHub to catch up.
  --timeout DURATION  Seconds or 45s, 30m, 1h. Default 30m.
  --no-events         Poll every 30s instead of listening for events.

Exit status: 0 all checks passed and nothing else changed, 1 needs attention,
8 timed out with work still pending, 2 usage or GitHub error.
EOF
}

die() { echo "wait-pr: $*" >&2; exit 2; }

to_seconds() {
  case $1 in
    *h) echo $(( ${1%h} * 3600 )) ;;
    *m) echo $(( ${1%m} * 60 )) ;;
    *s) echo "${1%s}" ;;
    *) echo "$1" ;;
  esac
}

pr="" want_head="" timeout=1800 use_events=1
while [ $# -gt 0 ]; do
  case $1 in
    --head) [ $# -ge 2 ] || die "--head needs a SHA"; want_head=$2; shift 2 ;;
    --timeout) [ $# -ge 2 ] || die "--timeout needs a duration"; timeout=$(to_seconds "$2"); shift 2 ;;
    --no-events) use_events=0; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown option $1" ;;
    *) [ -z "$pr" ] || die "only one pull request"; pr=$1; shift ;;
  esac
done
[ -n "$pr" ] || { usage >&2; exit 2; }
case $timeout in ''|*[!0-9]*) die "bad timeout" ;; esac

url=$(gh pr view "$pr" --json url --jq .url 2>/dev/null) || die "cannot find pull request $pr"

tmp=$(mktemp -d)
lpid=""
cleanup() {
  if [ -n "$lpid" ]; then kill "$lpid" 2>/dev/null; wait "$lpid" 2>/dev/null; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

start=$(date +%s)
deadline=$(( start + timeout ))
mode="polling"
mode_note=""
TAB=$(printf '\t')

if [ "$use_events" = 1 ]; then
  types=com.github.pull_request.check_suite.status.changed.v1
  types=$types,com.github.pull_request.review.submitted.v1
  types=$types,com.github.pull_request.comment.created.v1
  types=$types,com.github.pull_request.head.changed.v1
  types=$types,com.github.pull_request.merge_conflict.v1
  types=$types,com.github.pull_request.state.changed.v1
  gh event listen --resource "$url" --follow --event "$types" --jq .type \
    >"$tmp/events" 2>"$tmp/listen.err" &
  lpid=$!
  i=0
  while [ $i -lt 30 ]; do
    if grep -q "Listening for events" "$tmp/listen.err" 2>/dev/null; then
      mode="events"; break
    fi
    kill -0 "$lpid" 2>/dev/null || break
    sleep 1; i=$((i + 1))
  done
  if [ "$mode" != events ]; then
    mode_note=$(grep -v '^$' "$tmp/listen.err" 2>/dev/null | head -1)
    [ -n "$mode_note" ] || mode_note="listener did not attach"
    kill "$lpid" 2>/dev/null; wait "$lpid" 2>/dev/null; lpid=""
  fi
fi

activity() {
  gh pr view "$url" --json reviews,comments 2>/dev/null --jq '
    (.reviews[] | ["review", (.id // .submittedAt), .author.login, .state,
      ((.body // "") | split("\n")[0] | .[0:100])]),
    (.comments[] | ["comment", .id, .author.login, "-",
      ((.body // "") | split("\n")[0] | .[0:100])])
    | @tsv'
}

# Everything already on the PR counts as seen. Read it after the listener
# attaches, because events from before that point are not delivered.
activity >"$tmp/activity" || die "cannot read pull request activity"
cut -f2 "$tmp/activity" >"$tmp/seen"

is_bot() {
  case $1 in *"[bot]"|github-actions|*-bot) return 0 ;; esac
  return 1
}

failures=0
reason="" status="" head_ok=0
evaluate() {
  local now pv state draft head mergeable merge review checks
  local total fail pending kind id author
  now=$(date +%s)
  pv=$(gh pr view "$url" 2>/dev/null --json state,isDraft,headRefOid,mergeable,mergeStateStatus,reviewDecision \
    --jq '[.state, .isDraft, .headRefOid, .mergeable, .mergeStateStatus, (.reviewDecision // "")] | @tsv')
  checks=$(gh pr checks "$url" --json bucket,name,link --jq '.[] | [.bucket, .name, .link] | @tsv' 2>"$tmp/checks.err")
  if [ -z "$pv" ] || { [ -z "$checks" ] && ! grep -qi "no checks" "$tmp/checks.err"; }; then
    failures=$((failures + 1))
    if [ $failures -ge 5 ]; then reason="GitHub failed to answer five times in a row"; status=2; fi
    return
  fi
  failures=0
  printf '%s\n' "$pv" >"$tmp/pv"
  printf '%s\n' "$checks" | grep -v '^$' >"$tmp/checks"
  activity | grep -v -F -f "$tmp/seen" >"$tmp/new"
  IFS=$TAB read -r state draft head mergeable merge review <"$tmp/pv"

  [ -n "$want_head" ] || want_head=$head
  head_ok=0
  case $head in "$want_head"*) head_ok=1 ;; esac

  if [ "$state" != OPEN ]; then reason="pull request is $state"; status=1; return; fi
  if [ $head_ok = 0 ]; then
    [ $(( now - start )) -lt 120 ] && return
    reason="head is ${head:0:9}, expected ${want_head:0:9}"; status=1; return
  fi
  if [ "$mergeable" = CONFLICTING ]; then reason="merge conflict with the base branch"; status=1; return; fi
  if grep -q '^review' "$tmp/new"; then reason="new review"; status=1; return; fi
  while IFS=$TAB read -r kind id author _; do
    [ "$kind" = comment ] || continue
    is_bot "$author" && continue
    reason="new comment from $author"; status=1; return
  done <"$tmp/new"

  total=$(grep -c . "$tmp/checks")
  fail=$(grep -cE "^(fail|cancel)$TAB" "$tmp/checks")
  pending=$(grep -c "^pending$TAB" "$tmp/checks")
  if [ "$fail" -gt 0 ]; then reason="$fail of $total checks failed or were cancelled"; status=1; return; fi
  if [ "$total" -eq 0 ]; then
    if [ $(( now - start )) -ge 180 ]; then reason="no checks reported for this head after 3 minutes"; status=0; fi
    return
  fi
  if [ "$pending" -eq 0 ]; then reason="all $total checks passed"; status=0; fi
}

summary() {
  local state draft head mergeable merge review waited
  echo "PR: $url"
  if [ -s "$tmp/pv" ]; then
    IFS=$TAB read -r state draft head mergeable merge review <"$tmp/pv"
    echo "State: $state draft=$draft head=${head:0:9} mergeable=$mergeable merge_state=$merge review=${review:--}"
  fi
  if [ -s "$tmp/checks" ]; then
    printf 'Checks: %s passed or skipped, %s failed or cancelled, %s pending\n' \
      "$(grep -cE "^(pass|skipping)$TAB" "$tmp/checks")" \
      "$(grep -cE "^(fail|cancel)$TAB" "$tmp/checks")" \
      "$(grep -c "^pending$TAB" "$tmp/checks")"
    grep -E "^(fail|cancel|pending)$TAB" "$tmp/checks" | head -10 | sed 's/^/  /'
  else
    echo "Checks: none reported"
  fi
  if [ -s "$tmp/new" ]; then
    echo "New since the wait started:"
    cut -f1,3- "$tmp/new" | head -10 | sed 's/^/  /'
  fi
  waited=$(( $(date +%s) - start ))
  printf 'Waited %dm%02ds using %s%s, %s events\n' $((waited / 60)) $((waited % 60)) "$mode" "${mode_note:+ ($mode_note)}" "$(grep -c . "$tmp/events" 2>/dev/null || echo 0)"
}

finish() {
  echo "RESULT: $reason"
  summary
  exit "$status"
}

seen_events=0
next_check=0
while :; do
  now=$(date +%s)
  if [ "$now" -ge "$deadline" ]; then
    evaluate
    [ -n "$status" ] && finish
    if [ -s "$tmp/pv" ] && [ "$head_ok" = 0 ]; then
      reason="head never reached ${want_head:0:9}"; status=1; finish
    fi
    reason="timed out with work still pending"; status=8; finish
  fi
  if [ "$mode" = events ] && ! kill -0 "$lpid" 2>/dev/null; then
    mode="polling"; mode_note="event listener stopped"; lpid=""
  fi
  run=0
  if [ "$mode" = events ]; then
    n=$(grep -c . "$tmp/events")
    if [ "$n" != "$seen_events" ]; then seen_events=$n; run=1; fi
  fi
  [ "$now" -ge "$next_check" ] && run=1
  if [ $run = 1 ]; then
    evaluate
    [ -n "$status" ] && finish
    # Poll often until checks exist for the expected head. After that, events
    # carry the wait and a slow poll only covers events dropped on reconnect.
    if [ "$mode" = polling ] || [ ! -s "$tmp/checks" ] || [ "$head_ok" = 0 ]; then
      next_check=$(( $(date +%s) + 30 ))
    else
      next_check=$(( $(date +%s) + 300 ))
    fi
  fi
  sleep 3
done
