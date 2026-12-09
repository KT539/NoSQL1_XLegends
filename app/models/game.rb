class Game
  include Mongoid::Document
  include Mongoid::Timestamps

  field :name, type: String
  field :description, type: String
  field :image, type: String

  has_many :cards, dependent: :destroy
  has_many :openings

  index({ name: 1 }, { unique: true })

  validates :name, presence: true, uniqueness: true
end
