Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get "sign-in", to: "sessions#new", as: :sign_in
  post "sign-in", to: "sessions#create"
  delete "sign-out", to: "sessions#destroy", as: :sign_out

  post "bookings/calendar", to: "bookings#new", as: :booking_calendar
  resources :bookings, only: [:index, :new, :create] do
    patch :review, on: :member
    patch :cancel, on: :member
  end
  resources :training_results, only: :update
  resources :training_plans, only: [:index, :new, :create, :edit, :update, :destroy] do
    get :availability, on: :collection
  end
  resources :boats, only: :index do
    post :report, on: :member
  end
  resources :maintenance_duties, only: [] do
    member do
      patch :assign
      patch :complete
      patch :restore
      patch :reject_repair
    end
  end
  root "home#index"
end
