Rails.application.routes.draw do
  root "home#index"
  get "/about", to: "home#about", as: :about
  get "/status", to: "home#status"
  get "/metrics", to: "home#metrics"
  get "/cloud/state", to: "home#cloud_state", as: :cloud_state
  post "/cloud/select", to: "home#select_cloud_mode", as: :select_cloud_mode
  post "/chat", to: "home#chat", as: :chat
  post "/lobby", to: "home#lobby", as: :lobby
  post "/load-cigarette", to: "home#load_cigarette", as: :load_cigarette
end
