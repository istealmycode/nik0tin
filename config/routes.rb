Rails.application.routes.draw do
  root "home#index"
  get "/about", to: "home#about", as: :about
  get "/status", to: "home#status"
  get "/metrics", to: "home#metrics"
  post "/chat", to: "home#chat", as: :chat
  post "/load-cigarette", to: "home#load_cigarette", as: :load_cigarette
end
