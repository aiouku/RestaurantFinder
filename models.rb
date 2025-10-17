require 'bundler/setup'
Bundler.require

ActiveRecord::Base.establish_connection
class Restaurant < ActiveRecord::Base
    belongs_to :user 
    has_many :favorites
    has_many :users, through: :favorites
end
class User < ActiveRecord::Base
    has_secure_password
    has_many :favorites 
    has_many :restaurants, through: :favorites
    validates :password, format: { with: /[A-Za-z]/, message: "must include at least one letter" }
end
class Favorite < ActiveRecord::Base
    belongs_to :user
    belongs_to :restaurant
end
    