require "fileutils"

class Card
  include Mongoid::Document
  include Mongoid::Timestamps

  # Probabilités de tirage (%) et points "Souls" — CDC section 3.1
  RARITIES = {
    "common" => { weight: 60, souls: 1 },
    "rare"   => { weight: 30, souls: 5 },
    "epic"   => { weight: 9,  souls: 10 },
    "legend" => { weight: 1,  souls: 25 }
  }.freeze

  field :name, type: String
  field :number, type: Integer
  field :rarity, type: String
  field :description, type: String
  field :image, type: String
  field :image_identifier, type: String
  field :stats, type: Hash, default: {} # { attack:, health:, passive: } — attributs variables

  belongs_to :game
  has_many :inventories, dependent: :destroy

  index({ game_id: 1 })
  index({ game_id: 1, number: 1 }, { unique: true })
  index({ game_id: 1, rarity: 1 })

  validates :name, :number, presence: true
  validates :number, uniqueness: { scope: :game_id }
  validates :rarity, inclusion: { in: RARITIES.keys }

  def store_image(source)
    uploader = CardImageUploader.new(self)
    if image_identifier == source.basename.to_s
      uploader.retrieve_from_store!(image_identifier)
      return if uploader.file.exists? && FileUtils.compare_file(source, uploader.file.path)
    end

    File.open(source, "rb") { |file| uploader.store!(file) }
    self.image_identifier = uploader.identifier
  end

  def image_url
    return image if image_identifier.blank?

    stored_image_uploader.url
  end

  def render_svg(total: game.cards.count)
    artwork = stored_image_uploader&.file
    CardSvgRenderer.new.render(
      name: name, description: description, rarity: rarity,
      number: number, collection: game.name, total: total,
      image_path: (artwork.path if artwork&.exists?)
    )
  end

  def souls
    RARITIES.dig(rarity, :souls)
  end

  private

  def stored_image_uploader
    return if image_identifier.blank?

    CardImageUploader.new(self).tap do |uploader|
      uploader.retrieve_from_store!(image_identifier)
    end
  end
end
