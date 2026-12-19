# frozen_string_literal: true

module DatabasusRuby
  # Reads the `databasus_session` cookie that Databasus 3.80 and later set on a
  # completed sign-in, renew on use and delete on sign-out.
  module SessionCookie
    NAME = "databasus_session"

    # The start of a cookie in a Set-Cookie value. Faraday joins repeated
    # Set-Cookie headers with ", ", and the comma inside `Expires=Sat, 19 Dec`
    # is never followed by `name=`, so this splits cookies but not dates.
    COOKIE_START = /(?:\A|,)\s*(?=[!#$%&'*+\-.^_`|~0-9A-Za-z]+=)/

    module_function

    # @param response [Faraday::Response]
    # @return [String, nil] the session, "" when the response deletes the
    #   cookie, nil when it does not mention it
    def read(response)
      header = response.headers["set-cookie"]
      return nil if header.nil? || header.empty?

      header.split(COOKIE_START).each do |cookie|
        name, value = cookie.split(";", 2).first.to_s.split("=", 2)
        next unless name.to_s.strip == NAME

        return deleted?(cookie) ? "" : value.to_s.strip
      end
      nil
    end

    # The `Cookie` request header that sends `session` back.
    def header(session)
      "#{NAME}=#{session}"
    end

    # Go deletes a cookie with `Max-Age=0` (or a negative one).
    def deleted?(cookie)
      cookie.split(";").drop(1).any? do |attribute|
        key, value = attribute.split("=", 2).map(&:strip)
        key.casecmp?("Max-Age") && value.to_i <= 0
      end
    end
  end
end
