@tool
class_name RoadCurveBuilder
extends StaticBody3D
## Builds a smooth 90-degree curved modular road section with matching collision
## and lane markings using shared city road materials.

@export var inner_radius: float = 6.0
@export var road_width: float = 12.0
@export var segments: int = 12


func _ready() -> void:
	_build_curve()


func _build_curve() -> void:
	var mesh_node := get_node_or_null("CurveMesh") as MeshInstance3D
	var col_node := get_node_or_null("CurveCollider") as CollisionShape3D
	if not mesh_node or not col_node:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_r := inner_radius + road_width
	var verts_top := PackedVector3Array()

	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := t0 * PI * 0.5
		var a1 := t1 * PI * 0.5

		var p0_in := Vector3(cos(a0) * inner_radius, 0.0, sin(a0) * inner_radius)
		var p0_out := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var p1_in := Vector3(cos(a1) * inner_radius, 0.0, sin(a1) * inner_radius)
		var p1_out := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, t0 * 2.0))
		st.add_vertex(p0_in)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, t0 * 2.0))
		st.add_vertex(p0_out)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, t1 * 2.0))
		st.add_vertex(p1_out)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, t0 * 2.0))
		st.add_vertex(p0_in)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, t1 * 2.0))
		st.add_vertex(p1_out)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, t1 * 2.0))
		st.add_vertex(p1_in)

		verts_top.append(p0_in)
		verts_top.append(p0_out)
		verts_top.append(p1_out)
		verts_top.append(p0_in)
		verts_top.append(p1_out)
		verts_top.append(p1_in)

	var mat := load("res://assets/materials/city/mat_road_straight.tres") as Material
	if mat:
		st.set_material(mat)
	mesh_node.mesh = st.commit()

	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(verts_top)
	col_node.shape = concave
