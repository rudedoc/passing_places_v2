# PostGIS creates spatial_ref_sys itself: leave it out of schema.rb, or loading the schema
# would create it a second time.
ActiveRecord::SchemaDumper.ignore_tables += [ "spatial_ref_sys" ]
