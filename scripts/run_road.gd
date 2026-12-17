class_name RunRoad
extends Node3D
# Small things close to the car that make speed show: marker posts with reflectors along both edges, and tar patches, cracks and
# seams in the asphalt. Two draws in all. Where they stand comes from the metre they stand at, so nothing is stored.

var run: Node
var C: Dictionary = Game.CFG.road_dressing
var posts: MultiMesh
var tar: MultiMesh
var post0 := -99999
var tar0 := -99999

func setup(r: Node) -> void:
    run = r
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _block(st, Vector3(0.1, 1.0, 0.06), Vector3(0, 0.5, 0), Color(C.post))
    _block(st, Vector3(0.11, 0.16, 0.08), Vector3(0, 0.84, 0), Color(C.reflector))
    posts = _many(st.commit(), int(C.posts), RunShapes.material())
    var q := PlaneMesh.new()
    q.size = Vector2.ONE
    var m := StandardMaterial3D.new()
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.albedo_color = Color(0.1, 0.1, 0.11, float(C.tar_dark))
    m.roughness = 1.0
    tar = _many(q, int(C.tar), m)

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
    mm.custom_aabb = AABB(Vector3(-20, -1, -20000), Vector3(40, 3, 21000))
    var n := MultiMeshInstance3D.new()
    n.multimesh = mm
    n.material_override = mat
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(n)
    return mm

static func _dice(i: int, salt: int) -> float:
    return float(posmod(hash(Vector2i(i, salt)), 10007)) / 10007.0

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
            if side > 0.0:      # none across an exit ramp
                for e in run.track.exits:
                    var o: float = d - float(e.at) * run.scenery.metres_per_mile
                    if o > -14.0 and o < run.scenery.ramp_length + 22.0: show = false
            posts.set_instance_transform(i, Transform3D(Basis.IDENTITY if show else Basis.from_scale(Vector3.ZERO), Vector3(side * (run.ROAD_HALF + float(C.post_out)), 0.0, -d)))
    gap = float(C.tar_gap)
    first = int(floor((at - 16.0) / gap))
    if first != tar0:
        tar0 = first
        for i in range(tar.instance_count):
            var k := first + i
            var d := (k + _dice(k, 1)) * gap
            var kind := _dice(k, 2)
            var size := Vector3(run.ROAD_HALF * 2.0 - 0.9, 1.0, 0.09)      # a seam right across
            var x := 0.0
            if kind < 0.3:      # a patch in one lane
                size = Vector3(0.8 + 1.0 * _dice(k, 3), 1.0, 1.0 + 4.0 * _dice(k, 4))
                x = (_dice(k, 5) - 0.5) * (run.ROAD_HALF * 2.0 - 4.0)
            elif kind < 0.8:      # a crack running along
                size = Vector3(0.06 + 0.05 * _dice(k, 3), 1.0, 4.0 + 7.0 * _dice(k, 4))
                x = (_dice(k, 5) - 0.5) * (run.ROAD_HALF * 2.0 - 2.0)
            tar.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (_dice(k, 6) - 0.5) * (0.05 if kind < 0.3 or kind >= 0.8 else 0.4)) * Basis.from_scale(size), Vector3(x, 0.006, -d)))
