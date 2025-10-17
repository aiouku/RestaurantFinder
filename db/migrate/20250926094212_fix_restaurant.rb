
class FixRestaurant < ActiveRecord::Migration[6.1]
  def change
    remove_column :restaurants, :location, :integer
    remove_column :restaurants, :genre, :integer
    add_column :restaurants, :location, :string
    add_column :restaurants, :genre, :string
  end
end

