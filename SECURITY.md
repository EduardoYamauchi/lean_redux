# Security policy

## Reporting a vulnerability

Please do not open a public issue for a security problem.

Report it privately through GitHub:
<https://github.com/EduardoYamauchi/lean_redux/security/advisories/new>

Include what you found, how to reproduce it and which version is affected.
You should get a first answer within a week.

## Scope

In scope:

- A dependency that reaches apps through lean_redux, beyond the Flutter SDK.
- State, errors or persisted files leaking to places the app did not ask for.
- `LocalPersist` or `LocalJsonPersist` reading or writing outside the base
  directory set with `LocalPersist.setBaseDirectory`.
- Anything in the release process that could ship code other than what is in
  this repository.

Files written by `LocalPersist` are not encrypted. Do not store secrets in
them; use the platform keychain or keystore for that.

## Verifying a release

Every version from 2.0.1 on is published from CI, and its archive on pub.dev has a
signed SLSA build provenance. To check one:

```bash
curl -LO https://pub.dev/api/archives/lean_redux-2.3.0.tar.gz
gh attestation verify lean_redux-2.3.0.tar.gz --repo EduardoYamauchi/lean_redux
```

## Supported versions

Only the latest stable version receives fixes. Dev versions (ending in `-dev.N`) are
previews of the next one, and each is replaced by the next dev or stable version.
