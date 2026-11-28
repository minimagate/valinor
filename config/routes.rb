Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "courses#index"

  resources :courses, only: :show, param: :slug do
    get :chat, on: :member
  end
  resources :blocks, only: :show, param: :uid do
    resource :learned, only: %i[create destroy], controller: "learned"
  end
  resources :conversations, only: %i[new create show], param: :uid do
    resources :messages, only: :create
    get :sync, on: :member
  end
  resources :messages, only: [] do
    post :stop, on: :member
  end
  resource :memory, only: :show
end
