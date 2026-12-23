Rails.application.routes.draw do
  # Opening (page d'accueil)
  root "openings#index"

  resources :messages, only: :index
  get "messages/:username", to: "messages#show", as: :message_conv
  post "messages/:username", to: "messages#create"

  # F01 – Inscription, connexion, déconnexion
  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]

  # F02 – Compte : profil et statistiques
  resource :account, only: :show

  # F03 – Ouverture de boosters (POST /openings avec game_id)
  resources :openings, only: %i[index create show]

  # F04 / F05 – Bibliothèque → Collection (jeu) → Carte
  resources :games, only: %i[index show], path: "library"
  resources :cards, only: %i[index show] do
    get :image, on: :member
  end

  # F06 – Recherche et profil des joueurs
  resources :users, only: %i[index show]

  # F07 – Demandes et liste d'amis (update = accepter / refuser)
  resources :friendships, only: %i[index create update destroy]

  # F08 – Échanges (update = proposer des cartes, accepter, annuler)
  resources :trades, only: %i[show create update]

  # F09 – Card Opening Battle
  resources :battles, only: %i[index show create]

  # lets the admins reset user passwords
  namespace :admin do
    resources :users, only: [:index] do
      member do
        patch :reset_password
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
