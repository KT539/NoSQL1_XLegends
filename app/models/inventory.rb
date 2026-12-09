class Inventory
  include Mongoid::Document
  include Mongoid::Timestamps # created_at = date d'obtention

  field :quantity, type: Integer, default: 1

  belongs_to :user
  belongs_to :card

  index({ user_id: 1, card_id: 1 }, { unique: true })

  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :card_id, uniqueness: { scope: :user_id }
end
