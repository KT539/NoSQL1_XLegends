require "base64"

module OpeningsHelper
  def booster_packs(games)
    games_by_name = games.index_by(&:name)

    [
      ["Elden Ring", "elden_ring", 0x8c652c],
      ["Mass Effect", "mass_effect", 0x32679c],
      ["Skylanders", "skylanders", 0x368b39],
      ["GTA VI", "gta6", 0xa62a77]
    ].map do |name, file, color|
      {
        name: name,
        texture: image_path("boosters/#{file}.jpg"),
        card_back: image_path("template/XLegend-card-back.svg"),
        color: color,
        game_id: games_by_name[name]&.id&.to_s
      }
    end
  end

  def opening_card_image(card, total)
    "data:image/svg+xml;base64,#{Base64.strict_encode64(card.render_svg(total: total))}"
  end
end
