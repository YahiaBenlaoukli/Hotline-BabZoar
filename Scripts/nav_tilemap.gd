extends TileMapLayer

# Kept away from walls so enemies (24 px collision radius) never clip a corner
const AGENT_RADIUS := 28.0
## Atlas positions of the stone floor tiles, everything else sounds like grass
const FLOOR_TILES: Array[Vector2i] = [
	Vector2i(1, 16), Vector2i(2, 7), Vector2i(2, 16), Vector2i(3, 2), Vector2i(3, 16), Vector2i(3, 23),
	Vector2i(4, 3), Vector2i(4, 4), Vector2i(4, 7), Vector2i(4, 16), Vector2i(4, 22), Vector2i(5, 3),
	Vector2i(5, 4), Vector2i(13, 7), Vector2i(14, 5), Vector2i(14, 6), Vector2i(14, 7), Vector2i(14, 9),
	Vector2i(15, 5), Vector2i(15, 6), Vector2i(15, 8), Vector2i(15, 12), Vector2i(16, 6), Vector2i(16, 12),
	Vector2i(17, 5), Vector2i(17, 8), Vector2i(20, 1), Vector2i(23, 17), Vector2i(25, 18), Vector2i(25, 19),
	Vector2i(25, 20), Vector2i(26, 20), Vector2i(27, 12), Vector2i(27, 13), Vector2i(28, 10), Vector2i(28, 12),
	Vector2i(29, 20), Vector2i(30, 8), Vector2i(30, 11), Vector2i(30, 12), Vector2i(30, 18), Vector2i(30, 19),
	Vector2i(30, 20), Vector2i(31, 13), Vector2i(31, 15)
]

func is_floor(location: Vector2) -> bool:
	return get_cell_atlas_coords(local_to_map(to_local(location))) in FLOOR_TILES

## Replaces the per-tile navigation, which runs right up to (and through) walls
func _ready() -> void:
	navigation_enabled = false
	add_to_group("navigation_source")

	var polygon := NavigationPolygon.new()
	polygon.agent_radius = AGENT_RADIUS
	polygon.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	polygon.source_geometry_group_name = "navigation_source"
	polygon.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	var area := Rect2(get_used_rect())
	var size := Vector2(tile_set.tile_size)
	var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	polygon.add_outline(transform * (Transform2D().scaled(size) * corners))

	var source := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(polygon, source, get_parent())
	NavigationServer2D.bake_from_source_geometry_data(polygon, source)

	var region := NavigationRegion2D.new()
	region.navigation_polygon = polygon
	add_sibling.call_deferred(region)
