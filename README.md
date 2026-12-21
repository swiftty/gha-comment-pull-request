# Comment Pull Request

A composite GitHub Action that posts a pull request comment with the `gh` CLI
and keeps it up to date on later runs.

- The comment carries an invisible marker (`<!-- actions-comment-pull-request -->`).
- On the next run, the previous comment with the same marker is deleted and
  replaced, so the pull request timeline does not fill up with stale comments.
- Use `comment-key` to manage several independent comments (for example one per
  job or workflow).

## Requirements

- `gh` CLI on the runner (preinstalled on GitHub-hosted runners).
- A token allowed to comment: `pull-requests: write`, or `issues: write` when
  commenting through issue events.

## Usage

### Comment on the current pull request

```yaml
on: pull_request

permissions:
  contents: read
  pull-requests: write

jobs:
  preview:
    runs-on: ubuntu-latest
    steps:
      - uses: swiftty/gha-comment-pull-request@v0.0.0
        with:
          message: |
            ## Preview
            https://preview.example.com
```

### Update the same comment on every run

```yaml
- uses: swiftty/gha-comment-pull-request@v0.0.0
  with:
    comment-key: coverage
    message: "coverage: ${{ steps.test.outputs.coverage }}"
```

### Pass the pull request number explicitly

Useful for `workflow_dispatch`, `schedule`, `push`, or any event without pull
request context.

```yaml
on:
  workflow_dispatch:
    inputs:
      pull-request:
        description: Pull request number
        required: true

jobs:
  comment:
    runs-on: ubuntu-latest
    steps:
      - uses: swiftty/gha-comment-pull-request@v0.0.0
        with:
          pull-request-number: ${{ inputs.pull-request }}
          message: "Manual run finished."
```

### Long body from a file

```yaml
- uses: swiftty/gha-comment-pull-request@v0.0.0
  with:
    message-file: report.md
```

### Attach images or videos

```yaml
- uses: swiftty/gha-comment-pull-request@v0.0.0
  with:
    message: "Screenshots"
    attach: |
      screenshot.png
      demo.mp4
```

## Inputs

| Name                  | Required | Default             | Description                                                                                                  |
| --------------------- | -------- | ------------------- | ------------------------------------------------------------------------------------------------------------ |
| `message`             | no       | `''`                | Comment body. One of `message` or `message-file` is required.                                                |
| `message-file`        | no       | `''`                | File containing the comment body. Takes precedence over `message`.                                           |
| `comment-key`         | no       | `''`                | Marker key. Comments with the same key are updated together.                                                 |
| `attach`              | no       | `''`                | Image or video paths to attach, one per line.                                                                |
| `pull-request-number` | no       | `''`                | Pull request to comment on. Falls back to `github.event.pull_request.number` or `github.event.issue.number`. |
| `repository`          | no       | `github.repository` | Target repository in `owner/name` form.                                                                      |
| `github-token`        | no       | `github.token`      | Token used by `gh`.                                                                                          |

## Outputs

| Name          | Description                |
| ------------- | -------------------------- |
| `comment-url` | URL of the posted comment. |

## Notes

- On `pull_request` events from forks the `GITHUB_TOKEN` is read-only. Use
  `pull_request_target` or a personal access token / GitHub App token if the
  comment must be posted.
- GitHub Enterprise Server is supported: `GH_HOST` is derived from
  `GITHUB_SERVER_URL`.
- Give each workflow or job its own `comment-key` so they do not overwrite each
  other's comments.
