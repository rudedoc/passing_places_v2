Rails.application.routes.draw do
  root "books#index"

  # One page per step for each book: show is step 1 (text), then measure,
  # passages, stories, lookups, choices, map and wikidata.
  resources :books, only: %i[index show], param: :slug do
    member do
      get :measure
      get :passages
      get :stories
      get :lookups
      get :choices
      get :map
      get :wikidata
    end
  end
  resources :measurements, only: :index
  resources :stories, only: :show do
    resource :check, only: :update
  end
  resources :checks, only: :index
  resource :map, only: :show
  resources :llm_calls, only: :show
  resources :places, only: :show, param: :logainm_id

  get "up" => "rails/health#show", as: :rails_health_check
end
