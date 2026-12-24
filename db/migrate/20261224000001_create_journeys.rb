# A journey the phone is on, from Start to End: the stories it has told, so none is told
# twice, and when it may speak again. Where the phone has been is not kept.
class CreateJourneys < ActiveRecord::Migration[8.1]
  def change
    create_table :journeys do |t|
      t.string :client_id, null: false, index: { unique: true }
      t.datetime :started_at, null: false
      t.integer :story_ids, array: true, null: false, default: []
      t.integer :last_sequence, null: false, default: 0
      t.datetime :quiet_until
      t.datetime :finished_at
      t.string :finish_reason
      t.timestamps
    end
  end
end
