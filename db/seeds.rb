# Catalogue XLegend — idempotent pour des exécutions successives.
# Le numéro d'une carte est stable au sein de son jeu.
require "json"

collections = [
  { name: "Elden Ring", description: "Les légendes de l'Entre-terre.", file: "elden_ring_cards.json", image_directory: "EldenRing" },
  { name: "Mass Effect", description: "Les héros et antagonistes de la galaxie.", file: "mass_effect_cards.json", image_directory: "MassEffect" },
  { name: "Skylanders", description: "Les héros et protecteurs des Skylands.", file: "skylanders_cards.json", image_directory: "Skylanders" },
  { name: "GTA VI", description: "Les personnages et légendes de Leonida.", file: "gta6_cards.json", image_directory: "GTAVI" }
]

rarities = %w[common rare epic legend]

# Vérifier tous les fichiers avant de commencer les écritures.
catalogues = collections.map do |collection|
  path = Rails.root.join("db", "seeds", collection.fetch(:file))
  cards = JSON.parse(File.read(path, encoding: "UTF-8"))
  raise "Catalogue invalide : #{path}" unless cards.is_a?(Array) && cards.any?

  numbers = cards.map { |data| data.fetch("number") }
  unless numbers.all? { |n| n.is_a?(Integer) && n.positive? } && numbers.uniq == numbers
    raise "Numéros de cartes invalides ou dupliqués : #{path}"
  end
  unless cards.map { |data| data.fetch("rarity") }.uniq.sort == rarities.sort
    raise "Raretés invalides ou manquantes : #{path}"
  end
  image_directory = Rails.root.join("app/assets/images/card_image", collection.fetch(:image_directory))
  cards = cards.map do |data|
    data.fetch("name")
    data.fetch("description")
    stats = data.fetch("stats")
    unless %w[attack health].all? { |key| stats[key].is_a?(Integer) && (1..10).cover?(stats[key]) }
      raise "Statistiques invalides : #{path}, carte #{data['number']}"
    end

    filename = data["image_file"]
    source = if filename
      unless filename.is_a?(String) && filename.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\.jpg\z/)
        raise "Nom d’illustration invalide : #{path}, carte #{data['number']}"
      end

      image_directory.join(filename).tap do |image_path|
        raise "Illustration introuvable : #{image_path}" unless image_path.file?
      end
    end
    [data, source]
  end
  [collection, cards]
end

catalogues.each do |collection, cards|
  game = Game.find_or_initialize_by(name: collection.fetch(:name))
  game.description = collection.fetch(:description)
  game.save!

  cards.each do |data, source|
    card = Card.find_or_initialize_by(game: game, number: data.fetch("number"))
    card.assign_attributes(
      name: data.fetch("name"),
      rarity: data.fetch("rarity"),
      description: data.fetch("description"),
      stats: data.fetch("stats")
    )
    # Ne pas effacer une illustration ajoutée manuellement lors d'un nouveau seed.
    card.image = data["image"] unless data["image"].nil?
    card.store_image(source) if source
    card.save!
  end

  puts "#{game.name} : #{cards.size} cartes importées"
end

# Comptes de démonstration exclusivement en développement/test.
if Rails.env.development? || Rails.env.test?
  %w[alice bob].each do |username|
    User.find_or_create_by!(username: username) do |user|
      user.email = "#{username}@xlegend.test"
      user.password = "password"
    end
  end
end

puts "Seed : #{Game.count} jeux, #{Card.count} cartes, #{User.count} joueurs"
