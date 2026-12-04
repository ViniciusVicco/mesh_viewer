uniform MaterialInfo {
  vec4 base_color;
  vec4 lighting;
  vec4 shading_mode;
}
material_info;

in vec3 v_view_position;
in vec3 v_view_normal;
in vec4 v_color;

out vec4 frag_color;

void main() {
  vec3 direction_to_eye = normalize(-v_view_position);
  vec3 surface_normal = direction_to_eye;
  if (material_info.shading_mode.x > 0.5) {
    vec3 face_normal = cross(dFdx(v_view_position), dFdy(v_view_position));
    float face_normal_length = length(face_normal);
    if (face_normal_length > 0.0) {
      surface_normal = face_normal / face_normal_length;
    }
  } else {
    float vertex_normal_length = length(v_view_normal);
    if (vertex_normal_length > 0.0) {
      surface_normal = v_view_normal / vertex_normal_length;
    }
  }
  float facing_amount = abs(dot(surface_normal, direction_to_eye));
  float diffuse_factor =
      material_info.lighting.x + material_info.lighting.y * facing_amount;
  float specular_term =
      material_info.lighting.z * pow(facing_amount, material_info.lighting.w);
  vec3 base_rgb = material_info.shading_mode.y > 0.5
      ? v_color.rgb
      : material_info.base_color.rgb;
  vec3 lit_color =
      clamp(base_rgb * diffuse_factor + vec3(specular_term),
            0.0, 1.0);
  frag_color = vec4(lit_color * material_info.base_color.a,
                    material_info.base_color.a);
}
