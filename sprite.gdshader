shader_type canvas_item;

uniform float stun_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float flash_speed : hint_range(0.1, 10.0) = 6.0;
uniform vec4 stun_color : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float wobble_strength : hint_range(0.0, 0.05) = 0.008;

void fragment() {
    vec2 uv = UV;
    
    // Simple wobble effect
    float wobble_x = sin(TIME * flash_speed + uv.y * 10.0) * wobble_strength * stun_intensity;
    float wobble_y = cos(TIME * flash_speed * 1.2 + uv.x * 8.0) * wobble_strength * stun_intensity;
    vec2 distorted_uv = uv + vec2(wobble_x, wobble_y);
    
    // Get original color
    vec4 original_color = texture(TEXTURE, distorted_uv);
    
    // Simple desaturation
    float gray = dot(original_color.rgb, vec3(0.299, 0.587, 0.114));
    vec3 desaturated = mix(original_color.rgb, vec3(gray), 0.6 * stun_intensity);
    
    // Flash effect
    float flash = (sin(TIME * flash_speed) * 0.5 + 0.5) * stun_intensity;
    vec3 final_color = mix(desaturated, stun_color.rgb, flash * 0.7);
    
    COLOR = vec4(final_color, original_color.a);
}