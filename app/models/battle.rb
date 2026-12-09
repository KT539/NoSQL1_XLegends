class Battle
  include Mongoid::Document
  include Mongoid::Timestamps

  STATUSES = %w[pending finished].freeze

  field :player_ids, type: Array, default: []
  field :opening_ids, type: Array, default: []
  field :scores, type: Array, default: []
  field :status, type: String, default: "pending"

  belongs_to :winner, class_name: "User", optional: true # nil = égalité

  index({ player_ids: 1, created_at: -1 })

  validates :status, inclusion: { in: STATUSES }
end
