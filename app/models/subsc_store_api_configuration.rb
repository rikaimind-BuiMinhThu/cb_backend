class SubscStoreApiConfiguration < ApplicationRecord
  belongs_to :client
  has_many :scenarios, dependent: :nullify
end
