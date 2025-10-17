class CreateRestaurants < ActiveRecord::Migration[6.1]
  def change
    create_table :restaurants do |t|
      t.string :name
      t.integer :location
      t.integer :genre
      t.string :description
      t.timestamps
    end
  end
end
