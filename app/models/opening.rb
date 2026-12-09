class Opening
  include Mongoid::Document
  include Mongoid::Timestamps # created_at = opened_at

  CARDS_PER_BOOSTER = 5

  # Tableau simple (et non has_and_belongs_to_many) : un booster peut contenir deux fois la même carte
  field :card_ids, type: Array, default: []

  belongs_to :user
  belongs_to :game

  index({ user_id: 1, created_at: -1 })

  validates :card_ids, length: { is: CARDS_PER_BOOSTER }

  def cards
    by_id = Card.where(:_id.in => card_ids).index_by(&:id)
    card_ids.map { |id| by_id[id] }
  end

  def score
    cards.sum(&:souls)
  end
end
