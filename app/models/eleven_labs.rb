require "net/http"

# The phone's voice: Beckie, a library voice of ElevenLabs, by its model v4 (chosen 2 January
# 2027). Used only on the laptop, by RecordStories: the server has no key to it.
class ElevenLabs
  VOICE = { id: "SpA6eNczAK7oucJPiPpw", name: "Beckie" }.freeze
  MODEL = "eleven_v4".freeze
  FORMAT = "mp3_44100_128".freeze
  BYTES_A_SECOND = 16_000 # of that format, which is of one rate throughout
  CREDITS_A_CHARACTER = 0.4    # as charged on 2 January 2027; its price list says 1
  USD_A_THOUSAND = 99 / 600.0  # credits, on the Pro plan, 2 January 2027
  ENDPOINT = URI("https://api.elevenlabs.io/v1/text-to-speech/#{VOICE[:id]}?output_format=#{FORMAT}").freeze

  Reading = Struct.new(:audio, :credits)

  class Error < StandardError; end
  class Refused < Error; end # every reading after it would be too: no key, no permission, no credits left

  def read(script)
    response = post(model_id: MODEL, text: script)
    return Reading.new(response.body, response["character-cost"]&.to_i) if response.is_a?(Net::HTTPOK) && response.body.to_s.bytesize > BYTES_A_SECOND / 2

    message = "ElevenLabs #{response.code}: #{response.body.to_s.force_encoding("UTF-8").scrub[0, 300]}"
    raise [ 401, 402, 403 ].include?(response.code.to_i) ? Refused : Error, message
  rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError => error
    raise Error, "ElevenLabs connection failed (#{error.class}): #{error.message[0, 160]}"
  end

  private

  def post(body)
    request = Net::HTTP::Post.new(ENDPOINT, "Content-Type" => "application/json", "xi-api-key" => api_key)
    request.body = JSON.generate(body)
    Net::HTTP.start(ENDPOINT.hostname, ENDPOINT.port, use_ssl: true, open_timeout: 10, read_timeout: 180) { |http| http.request(request) }
  end

  def api_key = ENV["ELEVENLABS_API_KEY"].presence || raise(Refused, "no ElevenLabs API key: set ELEVENLABS_API_KEY")
end
