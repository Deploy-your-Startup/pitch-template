# Version the project's Factory checks

**Status**: Accepted

## Context

The Hub needs reproducible evidence for a landing page change. A successful
Astro build alone cannot establish that the generated site works in a browser.

## Decision

Declare the project's commands and review documents in
[startup-interface.yaml](../../startup-interface.yaml). Select them in
[factory.yaml](../../factory.yaml), build from the dependency lockfile and
exercise the same visitor scenarios used by the container suite. The worker
runs these commands in its own checkout and records a JUnit report.

## Consequences

The worker needs mise, Python 3 and Chromium system dependencies. It can
verify the site without a Docker socket or Cloudflare credentials. Project
owners maintain the two YAML files when they change their tools.

## Alternatives considered

Deriving checks from the task list would miss the browser tests. Requiring
a deployment for every trial would make local review depend on a live site.
