class_name RunRoad
extends Node3D
# Marker posts with reflectors along both edges of the road, close to the car, where they make speed show. One draw call. (Tar, cracks and
# seams are part of the road's surface: scripts/scenery_road.gdshader.) Where they stand comes from the metre they stand at, so nothing is stored.

var run: Node
var C: Dictionary = Game.CFG.road_dressing
var posts: MultiMesh
var post0 := -99999

func setup(r: Node) -> void:
    run = r
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _block(st, Vector3(0.1, 1.0, 0.06), Vector3(0, 0.5, 0), Color(C.post))
    _block(st, Vector3(0.11, 0.16, 0.08), Vector3(0, 0.84, 0), Color(C.reflector))
    posts = _many(st.commit(), int(C.posts), RunBend.paint())

func _block(st: SurfaceTool, size: Vector3, at: Vector3, color: Color) -> void:
    var b := BoxMesh.new()
    b.size = size
    var arr := b.get_mesh_arrays()
    for i in arr[Mesh.ARRAY_INDEX]:
        st.set_color(color)
        st.set_normal(arr[Mesh.ARRAY_NORMAL][i])
        st.add_vertex(arr[Mesh.ARRAY_VERTEX][i] + at)

func _many(mesh: Mesh, count: int, mat: Material) -> MultiMesh:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = count
    mm.custom_aabb = AABB(Vector3(-300, -200, -20000), Vector3(600, 400, 21000))
    var n := MultiMeshInstance3D.new()
    n.multimesh = mm
    n.material_override = mat
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(n)
    return mm

func tick() -> void:
    var at: float = run.prog * run.scenery.metres_per_mile
    position.z = at
    var gap := float(C.post_gap)
    var first := int(floor((at - 16.0) / gap))
    if first != post0:
        post0 = first
        for i in range(posts.instance_count):
            var k := first + i / 2
            var side := -1.0 if i % 2 == 0 else 1.0
            var d := k * gap
            var show := true
            if run.ramps.takes(d, side * (run.ROAD_HALF + float(C.post_out)), 0.6): show = false      # none across a ramp
            posts.set_instance_transform(i, Transform3D(Basis.IDENTITY if show else Basis.from_scale(Vector3.ZERO), Vector3(side * (run.ROAD_HALF + float(C.post_out)), 0.0, -d)))
