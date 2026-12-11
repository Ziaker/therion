extends SceneTree
## Gera os 8 meshes 3D com relevo otimizados (v3) a partir dos frames brancos (JSON + PNG).
## Melhorias v3:
## - Suavizacao Laplaciana/Gaussiana em 2 passos no interior do campo de altura
##   (elimina micro-degraus na curvatura lateral preservando borda z=0 e pico 0.30)
## - Descarta ~75%-88% de quads transparentes mantendo halo de 2 celulas
## - Calcula ARRAY_NORMAL suaves por diferencas finitas + ARRAY_COLOR (AO de cavidade)
## - Grava (altura, distancia radial) em UV2 e preserva custom_aabb canonico (2.45x2.45x0.30)
##
## Roda uma vez: godot --headless --path game --script res://tests/tools/build_hitfx3d_meshes.gd

const SRC := "res://vfx/hit_fx/frames3d/"
const OUT := "res://vfx/hit_fx/meshes/"
const SIZE := 2.45
const N := 128
const HEIGHT := 0.30
const HALO_CELLS := 2
const SMOOTH_PASSES := 2


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://vfx/hit_fx/meshes"))
	for i in range(8):
		var json_path := SRC + "hit_%02d.json" % i
		var png_path := SRC + "hit_%02d.png" % i
		var file := FileAccess.open(json_path, FileAccess.READ)
		if file == null:
			printerr("BUILD3D missing ", json_path)
			quit(1)
			return
		var data: Variant = JSON.parse_string(file.get_as_text())
		if typeof(data) != TYPE_DICTIONARY:
			printerr("BUILD3D bad json ", path_or_fallback(json_path))
			quit(1)
			return
		var img := Image.load_from_file(ProjectSettings.globalize_path(png_path))
		var mesh := _build_mesh(data, img)
		var out_path := OUT + "hit_%02d.res" % i
		var err := ResourceSaver.save(mesh, out_path)
		var vcount := mesh.surface_get_array_len(0)
		var tcount := mesh.surface_get_array_index_len(0) / 3
		print("BUILD3D_V3 ", out_path, " verts=", vcount, " tris=", tcount, " err=", err)
		if err != OK:
			quit(1)
			return
	quit(0)


func path_or_fallback(p: String) -> String:
	return p


func _build_mesh(data: Dictionary, img: Image) -> ArrayMesh:
	var stride := N + 1
	var heights_raw: Array = data["height"]
	var h_grid := PackedFloat32Array()
	h_grid.resize(stride * stride)
	var active := PackedByteArray()
	active.resize(stride * stride)

	var has_img := img != null and not img.is_empty()
	var img_w := img.get_width() if has_img else 0
	var img_h := img.get_height() if has_img else 0
	var max_h_orig := 0.0001

	for j in range(stride):
		var v := float(j) / float(N)
		var py := clampi(int(round(v * float(img_h - 1))), 0, maxi(img_h - 1, 0))
		for i in range(stride):
			var u := float(i) / float(N)
			var idx := j * stride + i
			var h := float(heights_raw[idx])
			h_grid[idx] = h
			max_h_orig = maxf(max_h_orig, h)
			var a := 0.0
			if has_img:
				var px := clampi(int(round(u * float(img_w - 1))), 0, maxi(img_w - 1, 0))
				a = img.get_pixel(px, py).a
			active[idx] = 1 if (h > 0.001 or a > 0.04) else 0

	# Suavizacao Gaussiana 3x3 em 2 passos somente onde h > 0 (remove degraus sem achatar picos)
	for _pass in range(SMOOTH_PASSES):
		var next_h := h_grid.duplicate()
		for j in range(1, N):
			for i in range(1, N):
				var idx := j * stride + i
				if h_grid[idx] <= 0.001:
					continue
				var sum := h_grid[idx] * 4.0
				sum += (h_grid[idx - 1] + h_grid[idx + 1] + h_grid[idx - stride] + h_grid[idx + stride]) * 2.0
				sum += h_grid[idx - stride - 1] + h_grid[idx - stride + 1] + h_grid[idx + stride - 1] + h_grid[idx + stride + 1]
				next_h[idx] = sum / 16.0
		h_grid = next_h

	# Re-normaliza o pico suavizado para manter a profundidade real de 0.30
	var max_h_smooth := 0.0001
	for idx in range(h_grid.size()):
		max_h_smooth = maxf(max_h_smooth, h_grid[idx])
	var renorm := minf(max_h_orig / max_h_smooth, 1.25)
	for idx in range(h_grid.size()):
		h_grid[idx] = clampf(h_grid[idx] * renorm, 0.0, 1.0)

	# Dilata a mascara ativa por HALO_CELLS para proteger o anti-aliasing das bordas
	var dilated := active.duplicate()
	for _step in range(HALO_CELLS):
		var next := dilated.duplicate()
		for j in range(stride):
			for i in range(stride):
				var idx := j * stride + i
				if dilated[idx] == 1:
					continue
				var hit := false
				for dj in range(-1, 2):
					var nj := j + dj
					if nj < 0 or nj >= stride:
						continue
					for di in range(-1, 2):
						var ni := i + di
						if ni < 0 or ni >= stride:
							continue
						if dilated[nj * stride + ni] == 1:
							hit = true
							break
					if hit:
						break
				if hit:
					next[idx] = 1
		dilated = next

	var cell_size := SIZE / float(N)
	var remap := PackedInt32Array()
	remap.resize(stride * stride)
	remap.fill(-1)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()

	var get_vert := func(i: int, j: int) -> int:
		var gidx := j * stride + i
		if remap[gidx] >= 0:
			return remap[gidx]
		var u := float(i) / float(N)
		var v := float(j) / float(N)
		var h := h_grid[gidx]
		var il := maxi(i - 1, 0)
		var ir := mini(i + 1, N)
		var ju := maxi(j - 1, 0)
		var jd := mini(j + 1, N)
		var dz_dx := (h_grid[j * stride + ir] - h_grid[j * stride + il]) * HEIGHT / (float(ir - il) * cell_size)
		var dz_dy := (h_grid[ju * stride + i] - h_grid[jd * stride + i]) * HEIGHT / (float(jd - ju) * cell_size)
		var n := Vector3(-dz_dx, -dz_dy, 1.0).normalized()
		var radial := clampf(Vector2(u - 0.5, v - 0.5).length() * 2.0, 0.0, 1.0)

		# AO de cavidade: diferenca entre altura local e media dos vizinhos (realca sulcos 3D)
		var avg_nb := (h_grid[j * stride + il] + h_grid[j * stride + ir] + h_grid[ju * stride + i] + h_grid[jd * stride + i]) * 0.25
		var cavity := clampf(0.84 + (h - avg_nb) * 1.8 + h * 0.16, 0.62, 1.0)

		var out_i := verts.size()
		remap[gidx] = out_i
		verts.append(Vector3((u - 0.5) * SIZE, (0.5 - v) * SIZE, h * HEIGHT))
		normals.append(n)
		colors.append(Color(cavity, cavity, cavity, 1.0))
		uvs.append(Vector2(u, v))
		uv2s.append(Vector2(h, radial))
		return out_i

	for j in range(N):
		for i in range(N):
			var g0 := j * stride + i
			if dilated[g0] == 0 and dilated[g0 + 1] == 0 and dilated[g0 + stride] == 0 and dilated[g0 + stride + 1] == 0:
				continue
			var a: int = get_vert.call(i, j)
			var b: int = get_vert.call(i + 1, j)
			var c: int = get_vert.call(i + 1, j + 1)
			var d: int = get_vert.call(i, j + 1)
			indices.append_array([a, b, c, a, c, d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-SIZE * 0.5, -SIZE * 0.5, 0.0), Vector3(SIZE, SIZE, HEIGHT))
	return mesh
