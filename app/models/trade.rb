class Trade
  include Mongoid::Document
  include Mongoid::Timestamps

  # pending   : demande envoyée, en attente de réponse (30 s max)
  # accepted  : les deux joueurs sont dans la salle d'échange
  # completed : les deux ont validé, inventaires échangés
  STATUSES = %w[pending accepted refused expired cancelled completed].freeze
  REQUEST_TIMEOUT = 30.seconds

  field :sender_card_ids, type: Array, default: []
  field :receiver_card_ids, type: Array, default: []
  field :sender_accepted, type: Mongoid::Boolean, default: false
  field :receiver_accepted, type: Mongoid::Boolean, default: false
  field :status, type: String, default: "pending"
  field :expires_at, type: Time, default: -> { Time.current + REQUEST_TIMEOUT }
  field :completed_at, type: Time

  belongs_to :sender, class_name: "User", inverse_of: :sent_trades
  belongs_to :receiver, class_name: "User", inverse_of: :received_trades

  index({ receiver_id: 1, status: 1 })
  index({ sender_id: 1, status: 1 })

  validates :status, inclusion: { in: STATUSES }

  def expired?
    status == "pending" && expires_at <= Time.current
  end
end
