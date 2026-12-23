# The session cookie only holds the id of the UserSession document
class UserSession
  include Mongoid::Document
  include Mongoid::Timestamps

  # max inactive time before expiration
  IDLE_TIMEOUT = 2.hours

  LAST_SEEN_UPDATE_INTERVAL = 5.minutes

  field :ip_address, type: String
  field :user_agent, type: String
  field :last_seen_at, type: Time

  belongs_to :user

  # TTL index from Claude
  index({ user_id: 1 })

  index({ last_seen_at: 1 }, { expire_after_seconds: IDLE_TIMEOUT.to_i })

  validates :last_seen_at, presence: true

  def self.active
    return where(last_seen_at: { "$gte" => IDLE_TIMEOUT.ago })
  end

  def expired?
    return last_seen_at < IDLE_TIMEOUT.ago
  end

  def record_activity
    if last_seen_at < LAST_SEEN_UPDATE_INTERVAL.ago
      set(last_seen_at: Time.current)
    end
  end

  def device_name
    return "#{browser_name} on #{operating_system}"
  end

  private

  def browser_name
    agent = user_agent.to_s

    if agent.include?("Edg/")
      return "Edge"
    elsif agent.include?("Firefox/")
      return "Firefox"
    elsif agent.include?("Chrome/")
      return "Chrome"
    elsif agent.include?("Safari/")
      return "Safari"
    else
      return "Unknown browser"
    end
  end

  def operating_system
    agent = user_agent.to_s

    if agent.include?("Android")
      return "Android"
    elsif agent.include?("iPhone") || agent.include?("iPad")
      return "iOS"
    elsif agent.include?("Windows")
      return "Windows"
    elsif agent.include?("Mac OS")
      return "macOS"
    elsif agent.include?("Linux")
      return "Linux"
    else
      return "unknown system"
    end
  end
end
