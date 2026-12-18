-- Ireland's OpenStreetMap landmarks for osm_features (bin/rails sources:osm): what a story
-- may name inside a place. Historic features of every kind, places of worship, monasteries,
-- graveyards, castles, churches, ruins, town gates, named bridges, crosses, towers, wells
-- and springs, heritage-listed features, and named attractions and museums: the kinds
-- FindLandmark looks for. Then, found only by their names ("named:"), buildings, amenities,
-- offices, hotels and parks with a name or an old name (the College of Surgeons, the GPO,
-- Mercer's Hospital), and streets with an old name (O'Connell Street, once Sackville
-- Street). Shops, pubs and cafes are left out, and places: Logainm says where places are.
-- One row each, at its point or the centre of its shape. osm2pgsql 2.x, flex output.
--
-- counties: the 32 counties' boundaries, with their Logainm ids, to give each feature its
-- county (LoadOsm). Not kept.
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

local counties = osm2pgsql.define_relation_table('counties', {
    { column = 'name', type = 'text', not_null = true },
    { column = 'logainm_id', type = 'text', not_null = true },
    { column = 'geom', type = 'multipolygon', projection = 4326, not_null = true }
})

local MAN_MADE = { bridge = true, cross = true, tower = true, lighthouse = true, obelisk = true, water_well = true, windmill = true, watermill = true }
local CHURCH = { church = true, chapel = true, cathedral = true }
local PLACE = { city = true, town = true, village = true, suburb = true }
local FOOD_AND_DRINK = { pub = true, bar = true, restaurant = true, cafe = true, fast_food = true, ice_cream = true,
                         nightclub = true, biergarten = true, food_court = true }

-- An old name ("old_name", "old_name:1750-1921").
local function old_named(tags)
    for key, _ in pairs(tags) do
        if string.sub(key, 1, 8) == 'old_name' then return true end
    end
    return false
end

local function named(tags) return tags.name ~= nil or old_named(tags) end

local function named_bridge(tags)
    if tags['bridge:name'] then return true end
    return tags.bridge ~= nil and tags.bridge ~= 'no' and string.find(string.lower(tags.name or ''), 'bridge', 1, true) ~= nil
end

local function kind_of(tags)
    if tags.type == 'boundary' or (tags.boundary and tags.historic == 'yes') then return nil end -- old wards
    if PLACE[tags.place] and tags.name and old_named(tags) then return 'place:' .. tags.place end -- Kingstown, now Dún Laoghaire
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
    if not named(tags) then return nil end
    if tags.highway then return old_named(tags) and 'named:street' or nil end
    if tags.amenity and FOOD_AND_DRINK[tags.amenity] then return nil end
    if tags.building and tags.building ~= 'no' then return 'named:building' end
    if tags.amenity then return 'named:amenity:' .. tags.amenity end
    if tags.office then return 'named:office' end
    if tags.tourism then return 'named:tourism:' .. tags.tourism end
    if tags.leisure == 'park' or tags.leisure == 'garden' then return 'named:' .. tags.leisure end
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
    local tags = object.tags
    if tags.admin_level == '6' and tags['logainm:ref'] and (tags.boundary == 'administrative' or tags.boundary == 'historic') then
        counties:insert({ name = string.gsub(tags.name or '', '^County ', ''), logainm_id = tags['logainm:ref'], geom = object:as_multipolygon() })
    end
    if kind_of(tags) == nil then return end
    local geom = object:as_multipolygon()
    if geom:is_null() then geom = object:as_multilinestring() end
    insert(object, geom)
end
