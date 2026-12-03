uniform FrameInfo {
  mat4 model_view_projection;
  mat4 model_view;
}
frame_info;

in vec3 position;
in vec3 normal;

out vec3 v_view_position;
out vec3 v_view_normal;

void main() {
  vec4 view_position = frame_info.model_view * vec4(position, 1.0);
  v_view_position = view_position.xyz;
  v_view_normal = mat3(frame_info.model_view) * normal;
  gl_Position = frame_info.model_view_projection * vec4(position, 1.0);
}
