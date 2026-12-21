#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${GH_TOKEN:-}" ]]; then
  echo "::error::github-token is required" >&2
  exit 1
fi
if [[ -z "${REPOSITORY:-}" ]]; then
  echo "::error::repository is required" >&2
  exit 1
fi
if [[ -z "${PR_NUMBER:-}" ]]; then
  echo "::error::pull request number is required; pass pull-request-number when the event has no pull request" >&2
  exit 1
fi

if ! [[ "${PR_NUMBER}" =~ ^[0-9]+$ ]]; then
  echo "::error::pull request number must be numeric, got '${PR_NUMBER}'" >&2
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "::error::gh CLI is not installed on this runner" >&2
  exit 1
fi

# Point gh at GitHub Enterprise Server when the workflow runs there.
if [[ -n "${GITHUB_SERVER_URL:-}" && "${GITHUB_SERVER_URL}" != "https://github.com" ]]; then
  gh_host="${GITHUB_SERVER_URL#*://}"
  export GH_HOST="${gh_host%%/*}"
fi

# message-file takes precedence so long bodies can be read from disk.
if [[ -n "${MESSAGE_FILE:-}" ]]; then
  if [[ ! -f "${MESSAGE_FILE}" ]]; then
    echo "::error::message-file not found: ${MESSAGE_FILE}" >&2
    exit 1
  fi
  body_source="$(cat "${MESSAGE_FILE}")"
else
  body_source="${MESSAGE:-}"
fi

if [[ -z "${body_source}" ]]; then
  echo "::error::message or message-file is required" >&2
  exit 1
fi

comment_key="${COMMENT_KEY:-}"
if [[ "${comment_key}" == *$'\n'* || "${comment_key}" == *$'\r'* ]]; then
  echo "::error::comment-key must not contain line breaks" >&2
  exit 1
fi

# Build the marker embedded as an HTML comment. It is invisible in rendered
# Markdown but lets later runs find the comment this action posted.
marker="<!-- actions-comment-pull-request"
if [[ -n "${comment_key}" ]]; then
  marker+=":${comment_key}"
fi
marker+=" -->"

body="${body_source}"$'\n\n'"${marker}"

# Escape the marker for use inside a jq string literal.
jq_marker="${marker//\\/\\\\}"
jq_marker="${jq_marker//\"/\\\"}"

# Walk the comment pages and stop at the first comment whose body contains the
# marker. Each page yields "<item count><TAB><first matched id>".
existing_id=""
page=1
per_page=100
while :; do
  page_info="$(
    gh api "repos/${REPOSITORY}/issues/${PR_NUMBER}/comments?per_page=${per_page}&page=${page}" \
      --jq "[length, (first(.[] | select(.body | contains(\"${jq_marker}\")) | .id) // \"\")] | @tsv"
  )"
  IFS=$'\t' read -r page_count page_id <<< "${page_info}"

  if [[ -n "${page_id}" ]]; then
    existing_id="${page_id}"
    break
  fi
  # A short page means this was the last one.
  if (( page_count < per_page )); then
    break
  fi
  page=$((page + 1))
done

if [[ -n "${existing_id}" ]]; then
  # No gh subcommand can delete a specific comment, so use the REST API.
  gh api \
    --method DELETE \
    "repos/${REPOSITORY}/issues/comments/${existing_id}"
fi

# Build --attach arguments from the newline-separated attach input.
attach_args=()
while IFS= read -r path; do
  path="${path%$'\r'}"
  [[ -z "${path}" ]] && continue
  attach_args+=(--attach "${path}")
done <<< "${ATTACH:-}"

# Create a new comment.
comment_url="$(
  gh pr comment "${PR_NUMBER}" \
    --repo "${REPOSITORY}" \
    --body "${body}" \
    ${attach_args[@]+"${attach_args[@]}"}
)"

echo "Commented: ${comment_url}"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  echo "comment-url=${comment_url}" >> "${GITHUB_OUTPUT}"
fi
