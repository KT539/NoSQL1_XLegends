# Catalogue XLegend — idempotent pour des exécutions successives.
# Le numéro d'une carte est stable au sein de son jeu.
require "json"

rarities = %w[common rare epic legend]

# Vérifier tous les fichiers avant de commencer les écritures.
catalogues = CardCatalogues::ALL.map do |collection|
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

# Users created before the role field existed get the default "player" role.
# ({ role: nil } also matches documents where the field is missing.)
User.where(role: nil).update_all(role: "player")

# Comptes de démonstration exclusivement en développement/test.
if Rails.env.development? || Rails.env.test?
  %w[alice bob].each do |username|
    User.find_or_create_by!(username: username) do |user|
      user.email = "#{username}@xlegend.test"
      user.password = "password"
    end
  end

  # Demo admin account, development/test only. Real admins are set with
  # bin/rails "xlegend:set_role[username,admin]" (see lib/tasks/roles.rake).
  User.find_or_create_by!(username: "admin") do |user|
    user.email = "admin@xlegend.test"
    user.password = "password"
    user.role = "admin"
  end

  # Demo sessions for the admin sessions page (/admin/sessions).
  # They use IP addresses from 203.0.113.0/24, a range reserved for examples,
  # so that running the seed again replaces them without touching real sessions.
  # No browser holds their cookie: revoking one only removes it from the list.
  UserSession.where(ip_address: /\A203\.0\.113\./).delete_all

  demo_sessions = [
    { username: "alice", ip: "203.0.113.10", minutes_ago: 2,
      user_agent: "Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0" },
    { username: "alice", ip: "203.0.113.11", minutes_ago: 40,
      user_agent: "Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Mobile Safari/537.36" },
    { username: "bob", ip: "203.0.113.20", minutes_ago: 15,
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36 Edg/140.0" },
    # About to expire: MongoDB's TTL index deletes it about 5 minutes after the seed.
    { username: "bob", ip: "203.0.113.21", minutes_ago: 115,
      user_agent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1" },
    # Another admin's session: the app must not let an admin revoke it.
    { username: "admin", ip: "203.0.113.30", minutes_ago: 30,
      user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15" }
  ]

  demo_sessions.each do |demo|
    last_seen_at = demo[:minutes_ago].minutes.ago

    UserSession.create!(
      user: User.find_by(username: demo[:username]),
      ip_address: demo[:ip],
      user_agent: demo[:user_agent],
      created_at: last_seen_at - 1.hour,
      last_seen_at: last_seen_at
    )
  end
end

puts "Seed : #{Game.count} jeux, #{Card.count} cartes, #{User.count} joueurs, #{UserSession.count} sessions"
