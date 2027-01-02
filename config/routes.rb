Rails.application.routes.draw do
  # www has a certificate of its own, and is sent to the bare domain.
  constraints(host: "www.passingplaces.app") do
    match "(*path)", to: redirect(status: 301) { |_params, request| "https://passingplaces.app#{request.fullpath}" }, via: :all
  end

  # The public pages, for reading: the map of stories, each story, each place and
  # each book. They show only Story.published: stories on the map, whose quote
  # is in the book, from books cleared for public release.
  root "home#show"
  resources :stories, only: :show
  resources :places, only: :show, param: :logainm_id
  resources :books, only: %i[index show], param: :slug
  get "told" => "told#show" # the stories at some places, for the panel beside a map of many
  get "privacy" => "pages#privacy"
  get "terms" => "pages#terms"
  get "contact" => "contacts#new"
  post "contact" => "contacts#create"
  get "how-it-works" => "funnels#show", as: :funnel # from the books to the map, step by step, in figures

  # The admin pages: every step's output, for checking the work. One page per
  # step for each book: show is step 1 (text), then measure, passages, stories,
  # lookups, choices, landmarks and wikidata. Step 7's page is the map, for one book
  # (/admin/map?book=slug) or all of them. Step 0 is candidates and rankings.
  namespace :admin do
    root "books#index"
    resources :books, only: %i[index show], param: :slug do
      member do
        get :measure
        get :passages
        get :stories
        get :lookups
        get :choices
        get :landmarks
        get :wikidata
      end
    end
    resources :candidates, only: :index # step 0, FindBooks: /admin/candidates?target=meath
    resources :rankings, only: :index # step 0, RankBooks: /admin/rankings?target=meath
    resources :stories, only: :show
    resources :reviews, only: %i[index show update], param: :story_id # thumbs up or down on each placed story
    resource :map, only: :show
    resources :llm_calls, only: :show
    resources :places, only: :show, param: :logainm_id
    resources :landmarks, only: :index # the monuments and OpenStreetMap features, and those near a place
    resources :ratings, only: :index # step 10, RateStories: /admin/ratings?band=2&book=slug
    resources :mendings, only: :index # step 11, MendStories: /admin/mendings?outcome=mended&book=slug
    resources :stretches, only: :index # step 12, ChooseStretch: /admin/stretches?county=Meath
    resources :recordings, only: :index # step 13, RecordStories: /admin/recordings?county=Meath
    resources :messages, only: %i[index destroy] # what people wrote on the contact page
    resource :encounter, only: :show # what the phone is told at a point, and the journeys it has been on
  end

  # The phone's API (mobile/): start or pick up a journey, report where the phone is and be
  # told a story or why the road is quiet, finish. See Api::V1::JourneysController.
  namespace :api do
    namespace :v1 do
      resources :journeys, only: :create do
        member do
          post :observations
          post :finish
        end
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
