# The contact page's "I am not a robot", with no other company's service. Ticking the box
# sets the reader's browser to find the number that, after the salt, makes the hash it was
# given: a second's work (captcha_controller.js). The spam of the first version's form came
# from scripts that run no page's code, and those never find it. Each is good once, for an hour.
class Captcha
  LIFE = 1.hour
  NUMBERS = 50_000 # the most a browser tries

  attr_reader :salt, :hash, :token

  def initialize
    @salt = SecureRandom.hex(16)
    @hash = self.class.digest(salt, SecureRandom.random_number(NUMBERS))
    @token = self.class.verifier.generate([ salt, hash ], expires_in: LIFE)
  end

  def self.solved?(token, number)
    salt, hash = verifier.verified(token.to_s)
    return false unless salt && number.to_s.match?(/\A\d{1,6}\z/)
    return false unless ActiveSupport::SecurityUtils.secure_compare(digest(salt, number.to_i), hash)

    Rails.cache.write("captcha/#{salt}", true, unless_exist: true, expires_in: LIFE)
  end

  def self.digest(salt, number) = Digest::SHA256.hexdigest("#{salt}#{number}")

  def self.verifier = Rails.application.message_verifier("captcha")
end
