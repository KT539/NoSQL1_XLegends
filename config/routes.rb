Rails.application.routes.draw do
  root "openings#index"

  resources :messages, only: :index
  get "messages/:username", to: "messages#show", as: :message_conv
  post "messages/:username", to: "messages#create"

  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]

  resource :account, only: :show


  resources :openings, only: %i[index create show]

  resources :games, only: %i[index show], path: "library"
  resources :cards, only: %i[index show] do
    get :image, on: :member
  end

  resources :users, only: %i[index show]

  resources :friendships, only: %i[index create update destroy]

  resources :trades, only: %i[show create update]

  resources :battles, only: %i[index show create]

  namespace :admin do
    resources :users, only: [:index] do
      member do
        patch :reset_password
        delete :revoke_sessions
      end
    end
    resources :user_sessions, only: [:index, :destroy], path: "sessions"
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
