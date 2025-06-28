shader_type canvas_item;

// Adjust the feather amount to control softness
uniform float feather_amount: hint_range(0, 1) = 0.07;

void fragment() {
    // Calculate distance to edges (0 at edges, 1 at center)
    vec2 edge_distance = min(UV, vec2(1.0) - UV);
    float min_edge = min(edge_distance.x, edge_distance.y);

    // Create smooth alpha transition
    float alpha = smoothstep(0.0, feather_amount * 0.5, min_edge);

    // Apply alpha to existing color
    COLOR = texture(TEXTURE, UV) * COLOR;
    COLOR.a *= alpha;
}