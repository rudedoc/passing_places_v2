Rails.application.routes.draw do
  root "books#index"

  # One page per step for each book: show is step 1 (text), then measure,
  # passages, stories, lookups, choices and wikidata. Step 7's page is the map,
  # for one book (/map?book=slug) or all of them.
  resources :books, only: %i[index show], param: :slug do
    member do
      get :measure
      get :passages
      get :stories
      get :lookups
      get :choices
      get :wikidata
    end
  end
  resources :candidates, only: :index # step 0, FindBooks: /candidates?target=meath
  resources :stories, only: :show
  resource :map, only: :show
  resources :llm_calls, only: :show
  resources :places, only: :show, param: :logainm_id

  get "up" => "rails/health#show", as: :rails_health_check
end
