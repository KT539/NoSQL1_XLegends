class CardImageUploader < CarrierWave::Uploader::Base
  storage :file

  def store_dir
    "uploads/cards/#{model.game_id}/#{model.number}"
  end

  def cache_dir
    Rails.root.join("tmp", "carrierwave").to_s
  end

  def move_to_store
    true
  end

  def extension_allowlist
    %w[jpg jpeg]
  end

  def content_type_allowlist
    [/\Aimage\/jpeg\z/]
  end
end
