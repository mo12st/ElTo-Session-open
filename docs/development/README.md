# Development

Use a disposable VM for installation and session testing. Do not run the system installer on a workstation to check a small change.

## Local Python checks

From the repository root:

```sh
python3 -m unittest discover -s elto-worlds/tests -v
python3 -m unittest discover -s taskbar -p 'test*.py' -v
```

These checks do not prove QML rendering, disk installation or hardware support. See the workflow definitions for the exact current C helper build, static checks and QML lint commands. Do not assume that every local test suite runs in CI.

## Changes

Keep work on a branch and open a focused pull request. Avoid unrelated formatting or file moves. Include the commands run, results, screenshots for visual work, and remaining limits. Never commit tokens, passwords, private logs, local machine identifiers or generated credentials.

For a visual change, inspect actual rendered output. A successful build is not a visual check.
