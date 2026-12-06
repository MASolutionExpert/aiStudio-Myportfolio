# Security Policy

## Supported versions

| Version | Supported |
|---|---|
| `v0.5.3-rc.*` (latest Preview) | yes |
| `v0.5.3` (Stable / latest) | yes |
| Anything older | no |

## Reporting a vulnerability

Please **do not open a public issue** for a security report.

Report it privately through GitHub's
[private vulnerability reporting](https://github.com/MASolutionExpert/aiStudio-Myportfolio/security/advisories/new)
page, which creates an advisory that only maintainers can see.

Include: affected version or image tag, the deployment mode (Docker Compose on Ubuntu/Debian),
a description of the impact, and reproduction steps. Remove any real credential from the report and
rotate it immediately — never paste a live token.

## Response targets

| Stage | Target |
|---|---|
| Acknowledgement | 3 business days |
| Triage and impact assessment | 7 business days |
| Fix published as the next Preview | 14 business days |
| Stable promotion | only after owner approval of the tested Preview |

## Scope notes

This project deploys as a single Docker Compose stack (Next.js app + Redis) behind host Nginx on
Ubuntu/Debian. The installer verifies every bundled file against its SHA-256 manifest before
installing, and the application image is published as an immutable, version-tagged artifact in GHCR.

Please do not report:

- Findings that require an attacker to already control the server shell.
- Missing hardening headers that are already covered by the CSP in `next.config.mjs`.
- Denial of service through deliberately large local uploads by an authenticated administrator.
