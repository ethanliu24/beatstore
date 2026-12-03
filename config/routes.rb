Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "pages#home"
  get "licensing", to: "pages#licensing"
  get "terms-of-service", to: "pages#terms_of_service"
  get "privacy", to: "pages#privacy"
  get "cookies", to: "pages#cookies"

  get "admin", to: "admin/dashboards#show", as: "admin"

  devise_for :users, path: "", controllers: {
    registrations: "users/registrations",
    sessions: "users/sessions",
    confirmations: "users/confirmations",
    passwords: "users/passwords",
    omniauth_callbacks: "users/omniauth_callbacks"
  }

  namespace :users do
    resource :profile, only: [ :edit, :update ]
    resources :hearts, only: [ :index ]
    resources :purchases, only: [ :index ]

    resource :legal_policies_acceptance do
      put :accept_all
      put :accept_necessary
    end
  end

  resources :tracks, only: [ :index, :show ] do
    resource :heart, only: [ :create, :destroy ], module: :tracks
    resource :play, only: [ :create ], module: :tracks, as: "increment_plays"

    collection do
      get :explore
    end
  end

  resources :comments, only: [ :create, :update, :destroy ] do
    member do
      post "like", to: "comments/interactions#like"
      delete "like", to: "comments/interactions#unlike"
      post "dislike", to: "comments/interactions#dislike"
      delete "dislike", to: "comments/interactions#undislike"
    end
  end

  resource :cart, only: [ :show ] do
    delete :clear
  end

  resources :cart_items, only: [ :create, :destroy ]

  resources :orders, only: [ :index ]

  resource :checkout, only: [ :create ] do
    get :success
    get :cancel
  end

  namespace :admin do
    resource :dashboard, only: [ :show ] do
      get :quick_stats
    end

    resources :tracks, except: [ :show ] do
      get :discarded, on: :collection
      patch :restore, on: :member
      delete :hard_delete, on: :member
    end

    resources :licenses, except: [ :show ] do
      member do
        post :apply_to_all
        delete :remove_from_all
      end
    end

    resources :transactions, only: [ :index, :show ]

    resources :recommendations, except: [ :show ] do
      collection do
        put :reorder, to: "reorder_all", as: "reorder"
      end

      member do
        put "reorder/:position", to: "reorder_one", as: "reorder"
      end
    end

    resources :metrics, only: [ :index ] do
      collection do
        get :dashboards
      end
    end

    authenticate :user, ->(user) { user.admin? } do
      mount MissionControl::Jobs::Engine, at: :jobs
      mount SolidErrors::Engine, at: :exceptions
    end
  end

  get "contact", to: "contacts#new", as: :contact
  post "contact", to: "contacts#create"

  namespace :api do
    resources :tracks, only: [ :show ]
    namespace :templates do
      get :contracts, to: "get_contract_templates"
    end

    namespace :metrics do
      # payments & fulfillments
      get :stripe_checkout_intent
      get :stripe_one_time_payment
      get :order_fulfillment_result

      # clean ups
      get :metrics_clean_up_finished

      # back ups
      get :backup_pg_dump_result
      get :backup_google_drive_upload_result
      get :clean_up_backup_artifact_result
      get :perform_snapshot_backup_result
    end
  end

  namespace :webhooks do
    namespace :stripe do
      post :payments
    end
  end

  scope :download, controller: :downloads do
    get "free_download/:id", to: "get_free_download", as: "get_free_download"
    scope "track/:id" do
      post :create_free_download, as: "create_free_download"
    end

    get "order/:id/item/:item_id/files/:file_id", to: "product_item", as: "download_product_item"
    get "order_item/:id/contract", to: "order_item_contract", as: "download_order_item_contract"
    get "license/:id/:entity/:entity_id/contract", to: "contract", as: "download_contract"
  end

  scope :location, controller: :locations do
    get "provinces", action: "provinces", as: "location_provinces"
  end

  scope :modal, controller: :modals do
    get :auth_prompt, action: "auth_prompt", as: "auth_prompt_modal"
    get :image_upload, action: "image_upload", as: "image_upload_modal"
    get :delete_account, action: "delete_account", as: "delete_account_modal"
    get :preview_contract, action: "preview_contract", as: "preview_contract_modal"
    get :clear_cart, action: "clear_cart", as: "clear_cart_modal"
    get "delete_comment/:id", action: "delete_comment", as: "delete_comment_modal"
    get "track_more_info/:id", action: "track_more_info", as: "track_more_info_modal"
    get "track_purchase/:id", action: "track_purchase", as: "track_purchase_modal"
    get "free_download/:id", action: "free_download", as: "free_download_modal"
  end
end
