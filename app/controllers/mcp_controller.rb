# MCP endpoint for AI agents: POST /mcp with a JSON-RPC message and "Authorization: Bearer <token>".
# Stateless Streamable HTTP without streaming. Tokens are created by an admin under Settings > AI agents.
class McpController < ActionController::API
  REQUESTS_PER_MINUTE = 300

  around_action { |_controller, action| I18n.with_locale(:en, &action) } # tool output is always English
  before_action :check_origin
  before_action :authenticate_token
  before_action :throttle

  def handle
    return head(:method_not_allowed, allow: "POST") unless request.post?

    payload = JSON.parse(request.raw_post)
    response = Mcp::Server.new(token: @token, base_url: request.base_url).handle(payload)
    return head(:accepted) if response.nil?

    render json: response
  rescue JSON::ParserError
    render json: Mcp::Server.parse_error, status: :bad_request
  end

  private

  # Browsers must not be able to drive the endpoint from another site (DNS rebinding protection).
  def check_origin
    origin = request.headers["Origin"]
    return if origin.blank?

    allowed = ENV.fetch("MCP_ALLOWED_ORIGINS", "").split(",").map(&:strip)
    return if allowed.include?(origin) || URI.parse(origin).host == request.host

    head :forbidden
  rescue URI::InvalidURIError
    head :forbidden
  end

  def authenticate_token
    plain = request.authorization.to_s[/\ABearer\s+(\S+)\z/i, 1]
    @token = ApiToken.authenticate(plain)
    return unauthorized unless @token

    @token.touch_used!
    Current.api_token = @token
  end

  def throttle
    count = begin
      Rails.cache.increment("mcp:#{@token.id}:#{Time.current.to_i / 60}", 1, expires_in: 2.minutes)
    rescue NotImplementedError
      nil # this cache store cannot count: skip throttling rather than fail
    end
    return unless count && count > REQUESTS_PER_MINUTE

    render json: { jsonrpc: "2.0", id: nil, error: { code: -32_000, message: "Rate limit exceeded" } }, status: :too_many_requests
  end

  def unauthorized
    response.headers["WWW-Authenticate"] = 'Bearer realm="real-estate-portfolio"'
    render json: { error: "unauthorized" }, status: :unauthorized
  end
end
