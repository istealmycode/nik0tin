Rails.application.routes.draw do
  root "home#index"
  get "/status", to: "home#status"
  post "/chat", to: "home#chat", as: :chat
  post "/load-cigarette", to: "home#load_cigarette", as: :load_cigarette
end
