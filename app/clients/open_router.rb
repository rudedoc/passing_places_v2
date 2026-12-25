require "net/http"

# Schema-constrained calls to one pinned model on OpenRouter: GLM 5.2, served by
# DeepInfra only, zero data retention, no fallback to another host or model.
# Every call is saved as an LlmCall, failures included, and a daily budget is
# checked before each one.
class OpenRouter
  ENDPOINT = URI("https://openrouter.ai/api/v1/chat/completions")
  MODEL = "z-ai/glm-5.2".freeze
  ROUTING = { order: [ "deepinfra" ], allow_fallbacks: false, require_parameters: true, zdr: true,
              max_price: { prompt: 1.0, completion: 3.0 } }.freeze
  # US$ per million tokens, used only when OpenRouter does not report the cost.
  PRICES = { input: 0.4875, output: 1.56 }.freeze
  RETRY_PAUSES = [ 10, 30 ].freeze
  TRANSIENT = /connection failed|timed out|OpenRouter (429|50\d)|no message content|overloaded/i

  class Error < StandardError
    attr_reader :llm_call

    def initialize(message, llm_call = nil)
      super(message)
      @llm_call = llm_call
    end

    # The model thought, or wrote, until it reached max_tokens: asked again, it seldom does.
    def ran_out? = message.start_with?("output reached max_tokens")
  end

  def initialize(purpose:, effort: "high", max_tokens: 16_000)
    @purpose = purpose
    @effort = effort
    @max_tokens = max_tokens
  end

  # Returns the saved LlmCall; its answer_json is the reply. Raises Error, with
  # the failed call attached, when no usable answer came back.
  def complete(system:, prompt:, schema:, subject: nil)
    attempts = 0
    begin
      attempts += 1
      call_once(system:, prompt:, schema:, subject:)
    rescue Error => error
      raise unless error.message.match?(TRANSIENT) && attempts <= RETRY_PAUSES.size

      sleep RETRY_PAUSES[attempts - 1]
      retry
    end
  end

  def self.daily_budget_usd = ENV.fetch("LLM_DAILY_BUDGET_USD", "10").to_f

  private

  def call_once(system:, prompt:, schema:, subject:)
    check_budget!
    request = {
      model: MODEL, max_tokens: @max_tokens, provider: ROUTING,
      reasoning: { effort: @effort, exclude: true },
      messages: [ { role: "system", content: system }, { role: "user", content: prompt } ],
      response_format: { type: "json_schema", json_schema: { name: "response", strict: true, schema: } }
    }
    call = LlmCall.create!(purpose: @purpose, model: MODEL, subject:, request:)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    response = post(request)
    call.update!(seconds: Process.clock_gettime(Process::CLOCK_MONOTONIC) - started)
    record(call, response)
    check_answer(call)
    call
  rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => error
    fail_with(call, "OpenRouter connection failed (#{error.class}): #{error.message[0, 160]}")
  end

  def post(request)
    http_request = Net::HTTP::Post.new(ENDPOINT)
    http_request["Authorization"] = "Bearer #{api_key}"
    http_request["Content-Type"] = "application/json"
    http_request["X-OpenRouter-Title"] = "Passing Places"
    http_request.body = JSON.generate(request)
    Net::HTTP.start(ENDPOINT.hostname, ENDPOINT.port, use_ssl: true, open_timeout: 10, read_timeout: 300) { |http| http.request(http_request) }
  end

  def record(call, response)
    payload = JSON.parse(response.body) rescue { "raw" => response.body.to_s[0, 2000] }
    usage = payload["usage"] || {}
    input, output = usage["prompt_tokens"].to_i, usage["completion_tokens"].to_i
    cost = usage["cost"] ? usage["cost"].to_d : (input * PRICES[:input] + output * PRICES[:output]) / 1_000_000
    call.update!(response: payload, provider: payload["provider"], input_tokens: input, output_tokens: output,
                 cost_micros: (cost * 1_000_000).round)
    fail_with(call, "OpenRouter #{response.code}: #{payload.dig('error', 'message') || response.body.to_s[0, 200]}") unless response.code.to_i.between?(200, 299)
  end

  def check_answer(call)
    finish = call.response.dig("choices", 0, "finish_reason").to_s
    fail_with(call, "output reached max_tokens=#{@max_tokens}") if %w[length max_tokens].include?(finish)
    fail_with(call, "OpenRouter response contained no message content") if call.answer.blank?
    call.answer_json
  rescue JSON::ParserError => error
    fail_with(call, "answer was not valid JSON: #{error.message[0, 160]}")
  end

  def fail_with(call, message)
    call&.update!(error: message)
    raise Error.new(message, call)
  end

  def check_budget!
    spent = LlmCall.spent_today_usd
    return if spent < self.class.daily_budget_usd

    raise Error, "daily LLM budget reached: $#{spent.round(2)} of $#{self.class.daily_budget_usd} (raise LLM_DAILY_BUDGET_USD to continue)"
  end

  def api_key
    ENV["OPENROUTER_API_KEY"].presence || Rails.application.credentials.dig(:openrouter, :api_key) or
      raise Error, "no OpenRouter API key: set OPENROUTER_API_KEY or credentials openrouter.api_key"
  end
end
