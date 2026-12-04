# Startup Factory workflow and interface

**Status**: Accepted

## Context

The Startup Factory needs the project's workflow, test policy and executable
checks before it can verify a feature. Those details change with the project.

## Decision

The project versions its feature workflow in [`factory.yaml`](../../factory.yaml)
and offers its test policy and check commands in
[`startup-interface.yaml`](../../startup-interface.yaml). The Factory reads
both files at the selected Git revision. Setup installs dependencies from
the lockfiles. The verifier builds the static site and runs the existing
browser suite directly against that build. The suite stores its generated
output under the ignored dependency directory so the verifier can check that
tracked files remain clean.

## Consequences

When check commands change, update the interface in the same commit. Use
`factory.yaml` to change the project's feature workflow. Template updates
preserve both files so the project can keep its own workflow and commands.

## Alternatives considered

The Factory could keep a separate list of commands for each Pitch project.
Keeping the interface in the project lets its owners review command changes
alongside the code they verify.
