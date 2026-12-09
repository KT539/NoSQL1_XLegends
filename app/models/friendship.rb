class Friendship
  include Mongoid::Document
  include Mongoid::Timestamps

  STATUSES = %w[pending accepted refused].freeze

  field :status, type: String, default: "pending"
  field :accepted_at, type: Time

  belongs_to :sender, class_name: "User", inverse_of: :sent_friendships
  belongs_to :receiver, class_name: "User", inverse_of: :received_friendships

  index({ sender_id: 1, receiver_id: 1 }, { unique: true })
  index({ receiver_id: 1, status: 1 })

  validates :status, inclusion: { in: STATUSES }
  validate :not_self

  private

  def not_self
    errors.add(:receiver, "ne peut pas être soi-même") if sender_id == receiver_id
  end
end
