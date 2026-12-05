Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get "sign-in", to: "sessions#new", as: :sign_in
  post "sign-in", to: "sessions#create"
  delete "sign-out", to: "sessions#destroy", as: :sign_out

  resources :bookings, only: [:index, :new, :create]
  root "bookings#index"
end
