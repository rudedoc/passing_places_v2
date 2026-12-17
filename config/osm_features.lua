-- Ireland's OpenStreetMap landmarks for osm_features (bin/rails sources:osm): what a story
-- may name inside a place. Historic features of every kind, places of worship, monasteries,
-- graveyards, castles, churches, ruins, town gates, named bridges, crosses, towers, wells
-- and springs, heritage-listed features, and named attractions and museums. Roads,
-- buildings, shops and places are left out: Logainm says where places are.
-- One row each, at its point or the centre of its shape. osm2pgsql 2.x, flex output.
local features = osm2pgsql.define_table({
    name = 'features',
    ids = { type = 'any', id_column = 'osm_id', type_column = 'osm_type' },
    columns = {
        { column = 'kind', type = 'text', not_null = true },
        { column = 'name', type = 'text' },
        { column = 'name_ga', type = 'text' },
        { column = 'tags', type = 'jsonb', not_null = true },
        { column = 'geom', type = 'point', projection = 4326, not_null = true }
    }
})

local MAN_MADE = { bridge = true, cross = true, tower = true, lighthouse = true, obelisk = true, water_well = true, windmill = true, watermill = true }
local CHURCH = { church = true, chapel = true, cathedral = true }

local function named_bridge(tags)
    if tags['bridge:name'] then return true end
    return tags.bridge ~= nil and tags.bridge ~= 'no' and string.find(string.lower(tags.name or ''), 'bridge', 1, true) ~= nil
end

local function kind_of(tags)
    if tags.historic and tags.historic ~= 'no' then return 'historic:' .. tags.historic end
    if tags.amenity == 'place_of_worship' then return 'worship' end
    if tags.amenity == 'monastery' or tags.building == 'monastery' then return 'monastery' end
    if tags.amenity == 'grave_yard' or tags.landuse == 'cemetery' then return 'burial' end
    if tags.building == 'castle' then return 'castle' end
    if CHURCH[tags.building] then return 'church' end
    if tags.ruins == 'yes' or tags.tourism == 'ruins' or tags.building == 'ruins' then return 'ruins' end
    if tags.barrier == 'city_gate' then return 'gate' end
    if MAN_MADE[tags.man_made] and (tags.name or tags.man_made == 'cross') then return 'man_made:' .. tags.man_made end
    if named_bridge(tags) then return 'bridge' end
    if tags.natural == 'spring' and tags.name then return 'spring' end
    if tags.heritage or tags['ref:IE:smr'] or tags['ref:IE:niah'] then return 'heritage' end
    if tags.name and (tags.tourism == 'attraction' or tags.tourism == 'museum') then return 'tourism:' .. tags.tourism end
    return nil
end

local function insert(object, geom)
    local kind = kind_of(object.tags)
    if kind == nil or geom:is_null() then return end
    features:insert({
        kind = kind,
        name = object.tags['bridge:name'] or object.tags.name,
        name_ga = object.tags['name:ga'],
        tags = object.tags,
        geom = geom:centroid()
    })
end

function osm2pgsql.process_node(object)
    if kind_of(object.tags) then insert(object, object:as_point()) end
end

function osm2pgsql.process_way(object)
    if kind_of(object.tags) == nil then return end
    local geom = object.is_closed and object:as_polygon() or nil
    if geom == nil or geom:is_null() then geom = object:as_linestring() end
    insert(object, geom)
end

function osm2pgsql.process_relation(object)
    if kind_of(object.tags) == nil then return end
    local geom = object:as_multipolygon()
    if geom:is_null() then geom = object:as_multilinestring() end
    insert(object, geom)
end
