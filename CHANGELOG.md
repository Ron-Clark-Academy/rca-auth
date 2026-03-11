## [Unreleased]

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
