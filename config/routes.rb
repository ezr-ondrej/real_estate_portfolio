Rails.application.routes.draw do
  root "dashboard#index"

  get "privacy", to: "pages#privacy", as: :privacy
  get "terms", to: "pages#terms", as: :terms

  resource :session, only: %i[new create destroy]
  get "login", to: "sessions#new"
  resource :locale, only: :update

  resources :properties
  resources :units, except: %i[index show] # managed from the property page
  resources :owners
  resources :parties
  resources :ownerships, except: %i[index show]
  resources :documents, only: %i[index show create destroy]
  resources :projects
  resources :budget_lines, except: %i[index show]
  resources :milestones, except: %i[index show]
  resources :warranties, except: %i[index show]
  resources :quotes
  resources :invoices
  resources :payments, except: %i[index show]
  resources :leases
  resources :rent_adjustments, except: %i[index show]
  resources :rent_payments, except: %i[index show]
  resource :bank_import, only: %i[new create]
  resources :bank_transactions, only: %i[index show] do
    member do
      post :pair
      delete :unpair
      post :ignore
      post :restore
    end
  end
  resources :rent_charges, only: :show do
    post :pair, on: :member
  end
  get "utilities", to: "utilities#overview", as: :utilities_overview
  resources :utility_contracts
  resources :utility_arrangements, except: %i[index show]
  resources :utility_advance_changes, except: %i[index show]
  resources :utility_bills
  resources :utility_shares, except: %i[index show]
  resources :utility_consumptions, except: %i[index show]
  resources :lease_advances, except: %i[index show]
  resources :service_settlements do
    member do
      post :recalculate
      post :issue
      post :settle
      post :reopen
    end
  end
  resources :service_settlement_lines, only: %i[edit update]
  resources :property_valuations, except: %i[index show]
  resources :loans
  resources :loan_terms, except: %i[index show]
  resources :incomes
  resources :expenses
  resources :roi_assumptions, only: %i[new create edit update]
  get "finance", to: "finance#index", as: :finance
  get "finance/:id", to: "finance#show", as: :property_finance
  resources :rulesets
  resources :users
  resources :api_tokens, only: %i[index new create destroy]
  resources :reminders do
    post :done, on: :member
  end
  match "mcp", to: "mcp#handle", via: %i[get post delete]
  resources :audit_logs, only: :index
  get "drive", to: "drive#index", as: :drive
  post "drive/link", to: "drive#link", as: :drive_link

  get "up" => "rails/health#show", as: :rails_health_check
end
