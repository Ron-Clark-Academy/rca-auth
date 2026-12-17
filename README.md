# RCA Auth
![example workflow](https://github.com/Ron-Clark-Academy/rca-auth/actions/workflows/main.yml/badge.svg)

A Ruby gem for JWT-based authentication with support for access/refresh token pairs, token blacklisting via Redis, and configurable token creation for password resets, passwordless logins, and more.

## Table of Contents

- [Installation](#installation)
- [Setup and Configuration](#setup-and-configuration)
- [Usage](#usage)
  - [Create access and refresh tokens](#create-access-and-refresh-tokens)
  - [Blacklist a token](#blacklist-a-token)
  - [Check if a token is blacklisted](#check-if-a-token-is-blacklisted)
  - [Create various other tokens](#create-various-other-tokens)
  - [Refresh tokens](#refresh-tokens)
  - [Idempotent refresh](#idempotent-refresh)
  - [Verify a token](#verify-a-token)
  - [Custom token actions](#custom-token-actions)
- [Integration Example](#integration-example)
  - [Login](#login)
  - [Logout](#logout)
  - [Token Refresh](#token-refresh)
  - [Authenticating Requests](#authenticating-requests)
- [Future improvements](#future-improvements)
- [Development](#development)

## Installation

Add this line to your application's Gemfile:

```ruby
gem "rca_auth", "~> 0.1", git: "https://github.com/Ron-Clark-Academy/rca-auth"
```

And then execute:
```bash
bundle install
```

## Setup and Configuration

The gem will need to be required in your code. Since the gem is loaded from a git repo, you'll need to require bundler/setup before requiring the gem.

```ruby
require "bundler/setup"
require "rca_auth"
```

Create a file in `config/initializers` called `rca_auth.rb` and add the following. Be sure to set the variables to the values you need for your project.

```ruby
RcaAuth.access_token_ttl_minutes = 5
RcaAuth.jwt_signing_algorithm = "<your hashing algorithm>"
RcaAuth.jwt_secret = "<your secret key>"
RcaAuth.password_reset_ttl_days = 2
RcaAuth.passwordless_login_ttl_minutes = 30
RcaAuth.refresh_token_ttl_days = 5
```

This gem relies on Redis. You'll need to provide a copy of a redis instance from the `redis` gem, found here: https://github.com/redis/redis-rb

```ruby
RcaAuth.redis = your redis instance
```

In a Rails app, all configuration fields are validated automatically on boot via a Railtie. If any are missing, the app will raise `RcaAuth::ConfigurationError` with a list of the missing fields. You can also call `RcaAuth.validate_configuration!` manually in non-Rails environments.

### Optional: idempotent refresh

[Idempotent refresh](#idempotent-refresh) is disabled by default. To enable it:

```ruby
RcaAuth.refresh_grace_enabled = true              # default: false
RcaAuth.refresh_grace_ttl_seconds = 4 * 60 * 60   # grace record lifetime (optional; defaults to 4 hours)
```

Both are optional and are not part of the validated configuration. You can also flip the feature at runtime without a deploy by setting the Redis key `rca_auth:refresh_grace_enabled` to `"1"` (on) or `"0"` (off); when the key is unset, `RcaAuth.refresh_grace_enabled?` falls back to the `refresh_grace_enabled` config value.

Grace requires an HMAC signing algorithm (`HS256` / `HS384` / `HS512`). Replay re-signs stored claims, which reproduces the exact, revocable token string only with a deterministic (HMAC) signature; under a non-HMAC algorithm the feature stays off even when enabled.

Grace writes are best-effort: a Redis failure while recording or looking up a grace record never blocks a successful refresh from returning its pair. Set `RcaAuth.logger` (e.g. `RcaAuth.logger = Rails.logger`) to capture those warnings; it defaults to a null logger.

## Usage
#### Create access and refresh tokens

```ruby
user_info = { id: 323, name: "John Doe", email: "example@example.com" }
tokens = RcaAuth::Authorizer.call(user_info:)
access_token = tokens[:access_token]
refresh_token = tokens[:refresh_token]

# Decoded access token
# {
#   dat: { id: 323, name: "John Doe", email: "example@example.com", action: "authentication" },
#   exp: 452546536562
# }
#
# Decoded refresh token
# {
#   dat: { id: 323, name: "John Doe", email: "example@example.com", action: "authentication_refresh" },
#   exp: 6587954543654
# }
```

#### Blacklist a token
Token will be stored in redis until it is expired.
This is useful for preventing reuse of old tokens.

```ruby
RcaAuth::TokenBlacklistWriter.call(token: access_token)
```

#### Check if a token is blacklisted

```ruby
RcaAuth::TokenBlacklist.contains?(token: access_token)
```

#### Create various other tokens

```ruby
RcaAuth::PasswordResetTokenCreator.call(user_id:)
RcaAuth::PasswordlessLoginTokenCreator.call(user_id:)
```
Password reset tokens will have an `action` claim of `"password_reset"`.
Passwordless login tokens will have an `action` claim of `"passwordless_login"`.

#### Refresh tokens
When an access token expires, use the refresh token to obtain a new token pair. The old access and refresh tokens are blacklisted to prevent reuse.

```ruby
new_tokens = RcaAuth::Refresher.call(
  access_token: expired_access_token,
  refresh_token:,
  user_info: { id: 323, name: "John Doe", email: "example@example.com" },
)

new_access_token = new_tokens[:access_token]
new_refresh_token = new_tokens[:refresh_token]
```

The Refresher will:
1. Verify the access token was issued by our system (signature check) and is not blacklisted, then blacklist it. Expiration is skipped since the access token is expected to be expired.
2. Verify the refresh token is valid, not expired, and not blacklisted, then blacklist it.
3. Issue a new access/refresh token pair via `Authorizer`.

#### Idempotent refresh

Because rotation blacklists the old pair, a refresh that is processed server-side but whose response never reaches the client (dropped connection, suspended tab) leaves the client holding a now-consumed pair; re-presenting it raises `TokenAlreadyUsedError`. Pass an `idempotency_key:` — a value the client generates and reuses on retry — to make the refresh safely retryable:

```ruby
new_tokens = RcaAuth::Refresher.call(
  access_token:,
  idempotency_key: client_supplied_key,
  refresh_token:,
  user_info:,
)
```

When the feature is enabled (see [Setup and Configuration](#setup-and-configuration)), a successful rotate records the issued pair — its claims only, re-signed on replay, so no signed token is stored at rest — keyed by `idempotency_key` and bound to the consumed refresh token's fingerprint, for `refresh_grace_ttl_seconds`. A later call presenting the same key **and** the same (now-consumed) refresh token gets that pair replayed instead of raising. A reuse with no key, a different key, or a different token still raises `TokenAlreadyUsedError`.

With the feature disabled, or when no `idempotency_key` is supplied, the refresh flow is unchanged.

#### Verify a token

```ruby
claims = RcaAuth::TokenConfirmer.call(
  action: RcaAuth::TOKEN_ACTION_PASSWORD_RESET,
  token:,
)
```

The `TokenConfirmer` verifies the token is not blacklisted, decodes it, validates the action matches, blacklists it, and returns the claims.

Options:
- `skip_blacklist: true` — skip blacklisting the token after confirmation (the blacklist is still *checked*, so a consumed token still raises)
- `skip_blacklist_check: true` — skip the blacklist *check*, so an already-consumed token decodes instead of raising `TokenAlreadyUsedError`. Use this when a caller must inspect a token the refresher is about to consume (see [Idempotent refresh](#idempotent-refresh)) and the consume/replay/revoke decision belongs to `Refresher`, not the precheck
- `skip_expiration_check: true` — allow expired tokens to be decoded (adds a 365-day leeway)
- `expiration_leeway: 60` — allow a specific leeway window (in seconds) for clock skew tolerance

Possible errors:
- `JWT::ExpiredSignature` — token has expired (and no leeway/skip was provided)
- `RcaAuth::TokenAlreadyUsedError` — token was already blacklisted
- `RcaAuth::InvalidTokenActionError` — token action does not match the expected action

#### Custom token actions

Use `SecurityTokenCreator` and `TokenConfirmer` directly to create and validate tokens for actions not included in the gem.

```ruby
# Create a custom token
token = RcaAuth::SecurityTokenCreator.call(
  action: "email_confirmation",
  claims: { user_id: 123, email: "user@example.com" },
  expires_at: 3.days.from_now,
)

# Validate the custom token
claims = RcaAuth::TokenConfirmer.call(
  action: "email_confirmation",
  token:,
)

claims[:user_id] # => 123
claims[:email]   # => "user@example.com"
```

The `action` string can be anything — it acts as a namespace to prevent tokens created for one purpose from being used for another. `TokenConfirmer` will raise `RcaAuth::InvalidTokenActionError` if the action in the token doesn't match the expected action.

## Integration Example

Below is an example of how to integrate this gem into a Rails API application using a `SessionsController` and an `ApplicationController` concern for token validation.

#### Login

When a user logs in, authenticate their credentials and issue a token pair.

```ruby
class SessionsController < ApplicationController
  def create
    user = find_user_and_verify_password

    tokens = RcaAuth::Authorizer.call(
      user_info: { id: user.id, email: user.email, name: user.name },
    )

    render json: tokens, status: :ok
  end
end
```

#### Logout

When a user logs out, blacklist the access and refresh tokens to prevent reuse.

```ruby
class SessionsController < ApplicationController
  def destroy
    RcaAuth::TokenBlacklistWriter.call(token: access_token)
    RcaAuth::TokenBlacklistWriter.call(token: refresh_token)

    head :no_content
  end
end
```

#### Token Refresh

When the access token expires, provide both tokens to obtain a new pair.

```ruby
class SessionsController < ApplicationController
  def refresh
    new_tokens = RcaAuth::Refresher.call(
      access_token:,
      refresh_token:,
      user_info:,
    )

    render json: new_tokens, status: :ok
  rescue JWT::ExpiredSignature
    render json: { error: "Refresh token has expired" }, status: :unauthorized
  rescue RcaAuth::TokenAlreadyUsedError => e
    # Use `e.message` to get the action associated with the token that was already used (e.g. "authentication" or "password_reset")
    render json: { error: "Access or Refresh token has already been blacklisted" }, status: :unauthorized
  rescue RcaAuth::InvalidTokenActionError
    render json: { error: "Invalid token" }, status: :unauthorized
  end
end
```

#### Authenticating Requests

Use a `before_action` to validate the access token on every request. The `TokenConfirmer` decodes the token and returns the claims, which can be used to identify the current user. 

Note that `skip_blacklist: true` is required here because `TokenConfirmer` blacklists tokens by default after confirmation. Without this, the access token would be blacklisted on the first request and rejected on every subsequent request.

```ruby
module Authenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_request
  end

  private

  def authenticate_request
    claims = RcaAuth::TokenConfirmer.call(
      action: RcaAuth::TOKEN_ACTION_AUTHENTICATION,
      skip_blacklist: true,
      token: access_token,
    )

    @current_user = User.find(claims[:user_id])
  rescue JWT::ExpiredSignature
  rescue JWT::DecodeError, RcaAuth::InvalidTokenActionError, RcaAuth::TokenAlreadyUsedError
  end
end
```

## Future improvements

- **`jti` (JWT ID) claim**: Add a unique identifier to each token. This would allow blacklisting by ID instead of storing the full token string in Redis, reducing memory usage and simplifying token revocation.

## Development

After checking out the repo, install dependencies.
```
bin/setup
``` 
or 
```
bundle
```

Run unit tests.
```
bundle exec rspec
```

Open an interactive console prompt that will allow you to experiment.
```
bin/console
```

To release a new version, update the version number in `version.rb`. Push that version update and related commits to GitHub.
