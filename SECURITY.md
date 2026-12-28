# Security

Hades is in preview and has not had an outside security review. [site/safety.md](site/safety.md) (public page: https://hades-mps.vercel.app/safety/) describes what agents can and cannot do, what the sandbox protects, and current limits.

## Report a vulnerability privately

Email **mpslabs@proton.me**, the contact in [site/settings.json](site/settings.json). Do not open a public GitHub issue, discussion or pull request for a vulnerability.

Please include:

- the affected Hades version (from About, or `hades --version`) and commit if known;
- the operating system, version and architecture;
- the impact: what an attacker or agent can do, and what does or does not stop it;
- safe reproduction steps or a minimal proof of concept;
- relevant logs or screenshots with secrets and personal data removed.

Do not send credentials, API keys, private keys, tokens, invite links, or other people's personal data. If sensitive material is needed to understand a report, say so first and share only what is necessary.

Reports about the Hades desktop app, the agent sandbox and permission rules, model-provider keys and sign-in, GitHub integration, the update and signing flow, the website source in this repository, and bundled Charon code in `charon/` are in scope for this private process. Problems in third-party services or dependencies should also go to their maintainers; tell us so we can coordinate if they affect Hades.

Reports are reviewed privately. No response time or fix time is promised. Please avoid public disclosure until a fix or mitigation has been agreed.
