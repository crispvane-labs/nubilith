# Security Policy — Nubilith

## Reporting a Vulnerability
If you discover a security vulnerability in Nubilith, please report it privately to:
- **Email:** support@crispvanelabs.com
- **Support Portal:** https://crispvanelabs.com/nubilith/support

Please do not open public issues for undisclosed security vulnerabilities.

## Response Targets
- Initial acknowledgement within **24 hours** for actively exploited or critical vulnerabilities.
- Triage assessment and remediation timeline within **72 hours**.

## Security Architecture
- Hardened macOS App Sandbox with strictly three least-privilege entitlements (`app-sandbox`, `network.client`, `personal-information.location`), no `get-task-allow` on Release builds, and stripped release symbols with remapped source paths.
- Ephemeral, cookie-free HTTPS-only (`TLS 1.2+`) client with response-size caps (`500 KB` geocoding / `2 MB` forecasts) and same-host HTTPS redirect enforcement.
- Bounded recursive-descent Boolean search parser (`256` chars, `64` tokens, `8` nesting levels) with zero user-supplied regular expressions.
- Zero third-party compiled runtime dependencies.
