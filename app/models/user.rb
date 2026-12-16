class User
  include Mongoid::Document
  include Mongoid::Timestamps
  include ActiveModel::SecurePassword

  FREE_BOOSTERS = 10
  PASSWORD_MIN_LENGTH = 8

  field :username, type: String
  field :email, type: String
  field :password_digest, type: String
  field :boosters, type: Integer, default: FREE_BOOSTERS
  field :coins, type: Integer, default: 0
  field :total_openings, type: Integer, default: 0

  has_secure_password

  has_many :inventories, dependent: :destroy
  has_many :openings, dependent: :destroy
  has_many :sent_friendships, class_name: "Friendship", inverse_of: :sender, dependent: :destroy
  has_many :received_friendships, class_name: "Friendship", inverse_of: :receiver, dependent: :destroy
  has_many :sent_trades, class_name: "Trade", inverse_of: :sender
  has_many :received_trades, class_name: "Trade", inverse_of: :receiver

  # case-insensitive usernames to reinforce uniqueness constraint, suggestion from Claude
  username_index_options = {
    unique: true,
    collation: { locale: "en", strength: 2 }
  }
  index({ username: 1 }, username_index_options)

  email_index_options = {
    unique: true,
    partial_filter_expression: { email: { "$type" => "string" } }
  }
  index({ email: 1 }, email_index_options)

  before_validation :normalize_credentials

  validates :username, presence: true, uniqueness: { case_sensitive: false },
                       length: { in: 3..20 }, format: { with: /\A[a-zA-Z0-9_]+\z/ }
  validates :email, uniqueness: { case_sensitive: false }, allow_blank: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :password, length: { minimum: PASSWORD_MIN_LENGTH }, allow_nil: true
  validates :boosters, :coins, :total_openings, numericality: { greater_than_or_equal_to: 0 }

  private

  def normalize_credentials
    if username != nil
      self.username = username.strip
    end

    if email.blank?
      self.email = nil
    else
      self.email = email.strip.downcase
    end
  end
end
