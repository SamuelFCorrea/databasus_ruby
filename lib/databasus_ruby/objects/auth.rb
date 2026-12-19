# frozen_string_literal: true

module DatabasusRuby
  # Obtaining a session. Every other endpoint needs it, so a completed sign-in
  # installs it on the client: Databasus 3.80 and later set the
  # `databasus_session` cookie (Client#session); earlier versions answered a
  # JWT in the body (Client#api_key).
  #
  #   client.auth.signin(email: "me@example.com", password: "secret")
  #   client.databases.list(workspace_id: id)
  #   client.auth.signout
  #
  # A 3.80 session lasts until it is signed out, so an unattended client
  # should call #signout when it is done instead of leaving one session per
  # run on the server.
  #
  # An account with two-factor sign-in answers CODE_REQUIRED: #signin raises
  # SignInCodeRequiredError and #verify_sign_in_code finishes it. An
  # authenticator-app account raises SignInAuthenticatorRequiredError.
  class Auth < Object
    include Endpoint

    # POST /sessions
    #
    # @return [DatabasusRuby::Object] the completed sign-in (`token`, `userId`, `email`)
    # @raise [DatabasusRuby::SignInCodeRequiredError] when the account needs the emailed code
    def signin(email:, password:, cloudflare_turnstile_token: nil)
      response = http_post("sessions", {
                             email: email,
                             password: password,
                             cloudflareTurnstileToken: cloudflare_turnstile_token
                           })
      outcome = object(response)
      case outcome.outcome
      when "CODE_REQUIRED"
        raise SignInCodeRequiredError.new(pending_sign_in_id: outcome.pending_sign_in_id, email: outcome.email)
      when *AUTHENTICATOR_OUTCOMES
        raise SignInAuthenticatorRequiredError.new(outcome: outcome.outcome,
                                                   pending_sign_in_id: outcome.pending_sign_in_id)
      end

      authorize response, outcome
    end

    # POST /sign-outs — ends the client's session; the user's other sessions
    # keep working. A client without a session (a pre-3.80 token, or never
    # signed in) has nothing to end and sends nothing. The client forgets the
    # session even when the request fails: a session the server refuses is no
    # use either.
    #
    # @return [true]
    def signout
      return true if client.session.to_s.empty?

      acknowledged(http_post("sign-outs"))
    ensure
      client.session = nil
    end

    # POST /pending-sign-ins/{id}/verify
    def verify_sign_in_code(pending_sign_in_id, code:, cloudflare_turnstile_token: nil)
      authorize http_post("pending-sign-ins/#{escape(pending_sign_in_id)}/verify", {
                            code: code,
                            cloudflareTurnstileToken: cloudflare_turnstile_token
                          })
    end

    # POST /users — self-registration, when the instance allows it.
    def signup(email:, name:, password:, cloudflare_turnstile_token: nil)
      authorize http_post("users", {
                            email: email,
                            name: name,
                            password: password,
                            cloudflareTurnstileToken: cloudflare_turnstile_token
                          })
    end

    # POST /password-resets — emails a reset code.
    def request_password_reset(email:, cloudflare_turnstile_token: nil)
      acknowledged(http_post("password-resets", { email: email, cloudflareTurnstileToken: cloudflare_turnstile_token }))
    end

    # POST /password-reset-completions
    def reset_password(email:, code:, new_password:)
      acknowledged(http_post("password-reset-completions", { email: email, code: code, newPassword: new_password }))
    end

    AUTHENTICATOR_OUTCOMES = %w[AUTHENTICATOR_CODE_REQUIRED AUTHENTICATOR_SETUP_REQUIRED].freeze
    private_constant :AUTHENTICATOR_OUTCOMES

    private

    # Installs the session cookie the response set (3.80+), or else the token
    # its body carries (earlier versions), and drops the other credential so a
    # stale one is not sent alongside.
    def authorize(response, result = object(response))
      session = SessionCookie.read(response)
      session.to_s.empty? ? install_token(result.token) : install_session(session)
      result
    end

    def install_session(session)
      client.session = session
      client.api_key = nil
    end

    def install_token(token)
      raise Error, "Databasus answered the sign-in without a session cookie or a token" if token.to_s.empty?

      client.api_key = token
      client.session = nil
    end
  end
end
