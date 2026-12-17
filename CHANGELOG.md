## [Unreleased]

## [0.2.1] - 2026-12-16

- `TokenConfirmer.call` accepts `skip_blacklist_check:` (default `false`). Unlike `skip_blacklist` (which skips only the blacklist write), this skips the blacklist read entirely, so a consumed token decodes instead of raising `TokenAlreadyUsedError`. This lets a host validate a refresh request's tokens (signature, action, expiry, session) without rejecting an already-consumed pair up front, leaving the consume/replay/revoke decision to `Refresher` — which is what makes `0.2.0`'s idempotent-refresh replay actually reachable behind host-side token prechecks.

## [0.2.0] - 2026-12-16

- Idempotent refresh: `Refresher.call` accepts an optional `idempotency_key:`. On a successful rotate it records the issued pair's claims (keyed by the key, bound to the consumed refresh token's fingerprint); a reuse that presents the same key and token replays that pair instead of raising `TokenAlreadyUsedError`, so a lost-response retry recovers rather than failing
- Replay stores token claims only (re-signed on replay), never a signed token string, so no usable credential is kept at rest
- Gated by `RcaAuth.refresh_grace_enabled?` (the `rca_auth:refresh_grace_enabled` Redis override, falling back to the `refresh_grace_enabled` config); off by default, so with it disabled or no key supplied the refresh flow is unchanged. Requires an HMAC signing algorithm (replay must re-sign to a byte-identical, revocable token); stays off under non-HMAC algorithms
- Grace writes are best-effort: a Redis failure while recording or looking up a grace record never prevents a successful rotate from returning its minted pair, and the failure is logged via the new optional `RcaAuth.logger` (defaults to a null logger)
- Configurable grace record lifetime via `refresh_grace_ttl_seconds` (defaults to 4 hours)
- New collaborators `RefreshGraceWriter` and `RefreshGraceReplayer`

## [0.1.0] - 2026-03-11

- JWT-based authentication with access and refresh token provisioning via `Authorizer`
- Token refresh flow via `Refresher` with automatic blacklisting of old token pairs
- Token verification via `TokenConfirmer` with configurable expiration leeway and skip options
- Token blacklisting via Redis with automatic TTL-based expiry (`TokenBlacklistWriter`, `TokenBlacklist`)
- Password reset token creation via `PasswordResetTokenCreator`
- Passwordless login token creation via `PasswordlessLoginTokenCreator`
- Low-level JWT encoding/decoding via `JwtEncoder` and `JwtDecoder`
- Centralized token creation via `SecurityTokenCreator`
- Configurable TTLs for all token types
- Configurable JWT secret and signing algorithm
