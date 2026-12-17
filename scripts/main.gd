extends Node3D

const SPEED := 5.8
const TURN_RATE := 9.0
const GOLD := Color("#e7bd70")
const DARK := Color(0.035, 0.045, 0.09, 0.94)
const CLASSES := {
 "Guerreiro": {"accent": Color("#d9a04e"), "desc":"Especialista em combate corpo a corpo, com alta defesa e resistência.", "skill":"Golpe Real", "damage":55},
 "Mago": {"accent": Color("#b58cff"), "desc":"Canaliza o poder do Aether para lançar magias devastadoras à distância.", "skill":"Orbe Arcano", "damage":70},
 "Assassino": {"accent": Color("#dc5368"), "desc":"Ágil e letal: ataca com velocidade e precisão.", "skill":"Lâminas Sombrias", "damage":48}
}
var hero: CharacterBody3D
var enemy: CharacterBody3D
var cam_pivot: Node3D
var cam: Camera3D
var ui: CanvasLayer
var lobby: Control
var hud: Control
var selected_class := "Guerreiro"
var in_game := false
var joystick := Vector2.ZERO
var move_touch := -1
var look_touch := -1
var last_look := Vector2.ZERO
var hp := 100
var xp := 0
var level := 1
var potions := 3
var enemy_hp := 100
var enemy_alive := true
var defeated_count := 0
var enemy_attack_timer := 0.0
var quest_complete := false
var elyra: Node3D
var hp_bar: ProgressBar
var info_label: Label
var class_label: Label
var move_pad: Control
var notice_timer := 0.0
var detail_texture: NoiseTexture2D
var hero_visual: Node3D
var enemy_visual: Node3D
var elyra_visual: Node3D
var hero_action_timer := 0.0
var terrain_noise: FastNoiseLite
var enemy_is_boss := false
var enemy_hp_max := 100
var skill_cooldown := 0.0
var gold := 0
var aether_shards := 0
var weapon_power := 0
var armor_rating := 0
var bag_panel: PanelContainer
var bag_summary: Label
var enemy_hp_bar: ProgressBar
var enemy_name_label: Label
var save_exists := false

func _ready() -> void:
 _create_detail_texture()
 get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 _build_world()
 _build_hero()
 _build_camera()
 _build_enemy()
 _build_elyra()
 _build_ui()
 _load_progress()
 _show_title()

func _process(delta: float) -> void:
 if skill_cooldown>0.0:
  skill_cooldown=maxf(0.0,skill_cooldown-delta)
 if is_instance_valid(cam_pivot) and is_instance_valid(hero):
  if in_game: cam_pivot.global_position = hero.global_position + Vector3(0,1.5,0)
 if notice_timer > 0:
  notice_timer -= delta
 if in_game:
  if enemy_alive and is_instance_valid(enemy):
   enemy.rotation.y += delta * 0.32
  _refresh_hud()

func _physics_process(delta: float) -> void:
 if not in_game or not is_instance_valid(hero): return
 hero_action_timer = maxf(0.0, hero_action_timer - delta)
 var axis := joystick
 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): axis.y -= 1
 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): axis.y += 1
 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): axis.x -= 1
 if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): axis.x += 1
 axis = axis.limit_length(1.0)
 var forward := -cam.global_basis.z
 forward.y = 0
 forward = forward.normalized()
 var right := cam.global_basis.x
 right.y = 0
 right = right.normalized()
 var dir := (right * axis.x + forward * -axis.y).normalized()
 hero.velocity.x = dir.x * SPEED
 hero.velocity.z = dir.z * SPEED
 if not hero.is_on_floor(): hero.velocity.y -= 22.0 * delta
 else: hero.velocity.y = -0.1
 if dir.length() > 0.05:
  hero.rotation.y = lerp_angle(hero.rotation.y, atan2(dir.x,dir.z), TURN_RATE * delta)
 hero.move_and_slide()
 if is_instance_valid(hero_visual) and hero_action_timer <= 0.0:
  _play_character_animation(hero_visual, "run" if dir.length() > 0.12 else "idle")
 if enemy_alive and is_instance_valid(enemy):
  var to_hero:Vector3 = hero.global_position-enemy.global_position
  to_hero.y=0
  var distance:=to_hero.length()
  if distance>1.45 and distance<24.0:
   var chase:=to_hero.normalized()
   var enemy_speed:=2.8 if enemy_is_boss else 2.0
   enemy.velocity.x=chase.x*enemy_speed
   enemy.velocity.z=chase.z*enemy_speed
   enemy.rotation.y=lerp_angle(enemy.rotation.y,atan2(chase.x,chase.z),4.0*delta)
  else:
   enemy.velocity.x=0
   enemy.velocity.z=0
  if not enemy.is_on_floor(): enemy.velocity.y-=22.0*delta
  else: enemy.velocity.y=-0.1
  enemy.move_and_slide()
  if is_instance_valid(enemy_visual):
   _play_character_animation(enemy_visual, "run" if distance > 1.8 else "idle")
  if distance<1.8:
   enemy_attack_timer-=delta
   if enemy_attack_timer<=0:
    var incoming:=15 if enemy_is_boss else 8
    hp=maxi(0,hp-maxi(2,incoming-armor_rating))
    enemy_attack_timer=1.35 if not enemy_is_boss else 1.0
    if hp<=0:
     hp=100
     gold=maxi(0,gold-20)
     hero.global_position=Vector3(0,-0.05,5)
     _save_progress()
   _notify("Elyra resgatou você. Você perdeu 20 moedas.")

func _build_world() -> void:
 var world := WorldEnvironment.new()
 var env := Environment.new()
 env.background_mode = Environment.BG_SKY
 var sky := Sky.new()
 var sm := ProceduralSkyMaterial.new()
 sm.sky_top_color = Color("#477dbb")
 sm.sky_horizon_color = Color("#f5b8a7")
 sm.ground_bottom_color = Color("#273a35")
 sm.ground_horizon_color = Color("#b5a17b")
 sky.sky_material = sm
 env.sky = sky
 env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color = Color("#e8d8ff")
 env.ambient_light_energy = 0.72
 env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
 env.glow_enabled = true
 env.glow_intensity = 0.55
 env.glow_bloom = 0.12
 env.fog_enabled = true
 env.fog_light_color = Color("#9fb8c7")
 env.fog_density = 0.006
 world.environment = env
 add_child(world)
 var sun := DirectionalLight3D.new()
 sun.rotation_degrees = Vector3(-48,-28,0)
 sun.light_energy = 1.05
 sun.directional_shadow_max_distance = 85.0
 sun.shadow_enabled = true
 add_child(sun)
 _build_terrain()
 _box("Caminho de pedra",Vector3(0,0.01,2),Vector3(6.2,0.12,70),Color("#82765f"))
 _box("Trilha para a gruta",Vector3(-18.0,0.015,-13.0),Vector3(35.0,0.12,3.3),Color("#786c58"))
 for i in range(24):
  var a := TAU * float(i)/24.0
  var r := 20.0 + float(i%3)*2.5
  _tree(Vector3(cos(a)*r,0,sin(a)*r))
 # Pedras e vegetacao espalhadas pelo bosque
 for i in range(18):
  var p:=Vector3(randf_range(-17,17),0,randf_range(-17,17))
  p.y = _terrain_height(terrain_noise, p.x, p.z)
  if absf(p.x)>4.5 or absf(p.z)>5.0:
   _rock(p,randf_range(0.45,1.0))
 for i in range(34):
  var p:=Vector3(randf_range(-16,16),0.02,randf_range(-16,16))
  p.y += _terrain_height(terrain_noise, p.x, p.z)
  if absf(p.x)>4.5 or absf(p.z)>5.0:
   _grass_clump(p)
 _castle()
 _build_village()
 _build_cave()
 _build_ancient_ruins()
 _cherry_tree(Vector3(8,0,-13))
 _crystal(Vector3(-1,1.4,-17))
 for i in range(12):
  _box("Laje",Vector3(randf_range(-5,5),0.09,randf_range(-5,8)),Vector3(randf_range(0.5,1.4),0.12,randf_range(0.5,1.2)),Color("#c6ae8a"))

func _build_terrain() -> void:
 terrain_noise = FastNoiseLite.new()
 var noise := terrain_noise
 noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
 noise.frequency = 0.028
 noise.fractal_octaves = 4
 noise.fractal_lacunarity = 2.1
 noise.fractal_gain = 0.48
 var surface := SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var resolution := 96
 var extent := 60.0
 for z in range(resolution):
  for x in range(resolution):
   var x0 := -extent + 2.0 * extent * float(x) / float(resolution)
   var x1 := -extent + 2.0 * extent * float(x + 1) / float(resolution)
   var z0 := -extent + 2.0 * extent * float(z) / float(resolution)
   var z1 := -extent + 2.0 * extent * float(z + 1) / float(resolution)
   var p00 := Vector3(x0, _terrain_height(noise, x0, z0), z0)
   var p10 := Vector3(x1, _terrain_height(noise, x1, z0), z0)
   var p01 := Vector3(x0, _terrain_height(noise, x0, z1), z1)
   var p11 := Vector3(x1, _terrain_height(noise, x1, z1), z1)
   _terrain_vertex(surface, p00)
   _terrain_vertex(surface, p01)
   _terrain_vertex(surface, p10)
   _terrain_vertex(surface, p10)
   _terrain_vertex(surface, p01)
   _terrain_vertex(surface, p11)
 var terrain_mesh := surface.commit()
 var terrain_instance := MeshInstance3D.new()
 terrain_instance.name = "Terreno esculpido do Vale de Aether"
 terrain_instance.mesh = terrain_mesh
 var terrain_material := StandardMaterial3D.new()
 terrain_material.albedo_color = Color("#8b9861")
 terrain_material.vertex_color_use_as_albedo = true
 terrain_material.albedo_texture = detail_texture
 terrain_material.uv1_scale = Vector3(0.16, 0.16, 0.16)
 terrain_material.roughness = 1.0
 terrain_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 terrain_instance.material_override = terrain_material
 add_child(terrain_instance)
 var ground_body := StaticBody3D.new()
 ground_body.name = "Colisao do terreno esculpido"
 var ground_collision := CollisionShape3D.new()
 var ground_shape := ConcavePolygonShape3D.new()
 ground_shape.set_faces(terrain_mesh.get_faces())
 ground_collision.shape = ground_shape
 ground_body.add_child(ground_collision)
 add_child(ground_body)

func _terrain_height(noise: FastNoiseLite, x: float, z: float) -> float:
 var distance := Vector2(x, z).length()
 var blend := clampf((distance - 11.0) / 27.0, 0.0, 1.0)
 blend = blend * blend * (3.0 - 2.0 * blend)
 var broad := noise.get_noise_2d(x, z) * 4.2
 var detail := noise.get_noise_2d(x * 2.7 + 91.0, z * 2.7 - 37.0) * 0.7
 var road_weight := clampf(1.0 - absf(x) / 6.5, 0.0, 1.0) * clampf(1.0 - absf(z + 1.0) / 37.0, 0.0, 1.0)
 road_weight = road_weight * road_weight * (3.0 - 2.0 * road_weight)
 var relief := (broad + detail) * blend * (1.0 - road_weight)
 return -0.05 + relief

func _terrain_vertex(surface: SurfaceTool, point: Vector3) -> void:
 var uv := Vector2(point.x, point.z) * 0.16
 surface.set_uv(uv)
 var elevation := clampf((point.y + 1.5) / 5.0, 0.0, 1.0)
 surface.set_color(Color(0.38 + elevation * 0.18, 0.43 + elevation * 0.16, 0.25 + elevation * 0.13, 1.0))
 surface.add_vertex(point)

func _box(n:String,p:Vector3,s:Vector3,c:Color) -> MeshInstance3D:
 var m := MeshInstance3D.new()
 var b := BoxMesh.new()
 b.size=s
 m.mesh=b
 m.position=p
 m.name=n
 m.material_override=_mat(c)
 add_child(m)
 return m

func _rock(p:Vector3,scale_value:float)->void:
 p.y = _terrain_height(terrain_noise, p.x, p.z)
 var rock:=_add_sphere(self,p+Vector3(0,scale_value*0.28,0),scale_value,Color("#777b78"))
 rock.scale=Vector3(1.2,0.72,0.9)
 rock.rotation_degrees=Vector3(randf_range(-15,15),randf_range(0,180),randf_range(-12,12))

func _grass_clump(p:Vector3)->void:
 for i in range(3):
  var blade:=MeshInstance3D.new()
  var mesh:=CylinderMesh.new()
  mesh.top_radius=0.015
  mesh.bottom_radius=0.055
  mesh.height=randf_range(0.28,0.52)
  blade.mesh=mesh
  blade.position=p+Vector3(randf_range(-0.16,0.16),mesh.height*0.5,randf_range(-0.16,0.16))
  blade.rotation_degrees=Vector3(randf_range(-12,12),randf_range(0,360),randf_range(-18,18))
  blade.material_override=_mat([Color("#91a95e"),Color("#6f9652"),Color("#b0b66a")][i],0.9)
  add_child(blade)
func _tree(p:Vector3) -> void:
 p.y = _terrain_height(terrain_noise, p.x, p.z)
 var trunk := MeshInstance3D.new()
 var trunk_mesh := CylinderMesh.new()
 trunk_mesh.top_radius = 0.16
 trunk_mesh.bottom_radius = 0.48
 trunk_mesh.height = 5.2
 trunk.mesh = trunk_mesh
 trunk.position = p + Vector3(0,2.6,0)
 trunk.material_override = _mat(Color("#59402f"), 0.96)
 add_child(trunk)
 for branch_index in range(5):
  var angle := TAU * float(branch_index) / 5.0 + randf_range(-0.18,0.18)
  var branch := MeshInstance3D.new()
  var branch_mesh := CylinderMesh.new()
  branch_mesh.top_radius = 0.045
  branch_mesh.bottom_radius = 0.13
  branch_mesh.height = 1.65
  branch.mesh = branch_mesh
  branch.position = p + Vector3(cos(angle)*0.68, 2.3 + float(branch_index%3)*0.58, sin(angle)*0.68)
  branch.rotation_degrees = Vector3(cos(angle)*-42, rad_to_deg(angle), sin(angle)*42)
  branch.material_override = trunk.material_override
  add_child(branch)
 var foliage_palette := [Color("#244f3d"),Color("#2d6247"),Color("#397653"),Color("#477f59")]
 for tier in range(4):
  var crown := MeshInstance3D.new()
  var crown_mesh := CylinderMesh.new()
  crown_mesh.top_radius = 0.08
  crown_mesh.bottom_radius = 1.75 - float(tier)*0.22
  crown_mesh.height = 2.35
  crown.mesh = crown_mesh
  crown.position = p + Vector3(randf_range(-0.16,0.16), 4.1 + float(tier)*0.95, randf_range(-0.16,0.16))
  crown.rotation_degrees = Vector3(randf_range(-3,3), randf_range(0,360), randf_range(-3,3))
  crown.material_override = _mat(foliage_palette[tier], 0.92)
  add_child(crown)

func _cherry_tree(p:Vector3) -> void:
 p.y = _terrain_height(terrain_noise, p.x, p.z)
 var trunk := MeshInstance3D.new()
 var cy := CylinderMesh.new()
 cy.top_radius=0.38
 cy.bottom_radius=0.75
 cy.height=7
 trunk.mesh=cy
 trunk.position=p+Vector3(0,3.5,0)
 trunk.material_override=_mat(Color("#553b39"))
 add_child(trunk)
 for i in range(13):
  var a:=TAU*float(i)/13.0
  var branch:=MeshInstance3D.new()
  var b:=CylinderMesh.new()
  b.top_radius=0.12
  b.bottom_radius=0.23
  b.height=3.2
  branch.mesh=b
  branch.position=p+Vector3(cos(a)*1.3,5.7+sin(a*2.0)*0.8,sin(a)*1.3)
  branch.rotation_degrees=Vector3(0,rad_to_deg(-a),-28)
  branch.material_override=_mat(Color("#654444"))
  add_child(branch)
 for i in range(32):
  var a:=randf()*TAU
  var r:=randf_range(1.5,5.4)
  var crown:=MeshInstance3D.new()
  var sp:=SphereMesh.new()
  sp.radius=randf_range(0.8,1.55)
  sp.height=sp.radius*1.55
  crown.mesh=sp
  crown.position=p+Vector3(cos(a)*r,6.0+randf_range(-0.8,2.4),sin(a)*r)
  crown.material_override=_mat([Color("#f4b6d2"),Color("#f8c7df"),Color("#eaa4c8")][i%3])
  add_child(crown)

func _castle() -> void:
 var stone := Color("#77899a")
 var pale_stone := Color("#a9b5bd")
 var base_y := _terrain_height(terrain_noise, 0.0, -29.0)
 _box("Fundação do castelo", Vector3(0,0.55+base_y,-29), Vector3(21,1.1,12), Color("#4d5862"))
 _box("Grande salão", Vector3(0,4.2+base_y,-29), Vector3(13,7.2,8), stone)
 _box("Ala oeste", Vector3(-7.1,3.1+base_y,-29), Vector3(4.2,5.4,8.5), pale_stone)
 _box("Ala leste", Vector3(7.1,3.1+base_y,-29), Vector3(4.2,5.4,8.5), pale_stone)
 for x in [-8.2,-4.0,4.0,8.2]:
  var tower := MeshInstance3D.new()
  var tower_mesh := CylinderMesh.new()
  tower_mesh.top_radius = 1.35
  tower_mesh.bottom_radius = 1.65
  tower_mesh.height = 12.0
  tower.mesh = tower_mesh
  tower.position = Vector3(x,6.0+base_y,-29)
  tower.material_override = _mat(Color("#9eabb7"),0.9)
  add_child(tower)
  var cap := MeshInstance3D.new()
  var cap_mesh := CylinderMesh.new()
  cap_mesh.top_radius = 0.0
  cap_mesh.bottom_radius = 1.65
  cap_mesh.height = 4.4
  cap.mesh = cap_mesh
  cap.position = Vector3(x,14.0+base_y,-29)
  cap.material_override = _mat(Color("#344c73"),0.82)
  add_child(cap)
  for merlon in range(8):
   var a := TAU * float(merlon) / 8.0
   var crenel := _box("Ameia da torre", Vector3(x+cos(a)*1.32,12.15+base_y,-29+sin(a)*1.32), Vector3(0.38,0.8,0.38), pale_stone)
   crenel.rotation.y = a
 _box("Portão principal", Vector3(0,2.15+base_y,-24.85), Vector3(3.1,4.3,0.35), Color("#342d32"))
 _box("Arco superior do portão", Vector3(0,4.35+base_y,-24.7), Vector3(4.1,0.6,0.8), Color("#c4a36d"))
 for side in [-1.0,1.0]:
  _box("Muralha lateral", Vector3(side*13.0,2.6+_terrain_height(terrain_noise,side*13.0,-20),-20), Vector3(2.1,5.2,21), stone)
  for merlon in range(7):
   _box("Ameia da muralha", Vector3(side*13.0,5.5+_terrain_height(terrain_noise,side*13.0,-28+float(merlon)*2.4),-28+float(merlon)*2.4), Vector3(2.3,0.75,0.9), pale_stone)

func _build_village() -> void:
 # Aldeia de Brumafria: praça, casas, poço e lampiões.
 _box("Estrada da aldeia",Vector3(17.0,0.035,13.0),Vector3(32.0,0.16,3.8),Color("#75694f"))
 var plaza_y:=_terrain_height(terrain_noise,25.0,16.0)
 _box("Praça de Brumafria",Vector3(25.0,plaza_y+0.08,16.0),Vector3(15.0,0.18,13.0),Color("#9a8d75"))
 var house_points:Array[Vector3]=[Vector3(20,0,8),Vector3(30,0,8),Vector3(19,0,23),Vector3(31,0,23),Vector3(25,0,2)]
 for i in range(house_points.size()):
  var p:=house_points[i]
  p.y=_terrain_height(terrain_noise,p.x,p.z)
  var width:=4.2 if i!=4 else 5.5
  var height:=3.2 if i!=4 else 4.0
  var wall:=Color("#9a8064") if i%2==0 else Color("#7e786d")
  _box("Casa de Brumafria",p+Vector3(0,height*0.5,0),Vector3(width,height,3.8),wall)
  var roof:=MeshInstance3D.new()
  var roof_mesh:=PrismMesh.new()
  roof_mesh.size=Vector3(width+0.8,2.3,4.4)
  roof.mesh=roof_mesh
  roof.position=p+Vector3(0,height+0.85,0)
  roof.material_override=_mat(Color("#493b39"),0.92)
  add_child(roof)
  _box("Porta de madeira",p+Vector3(0,1.05,-1.94),Vector3(0.95,2.1,0.14),Color("#493326"))
  _box("Janela iluminada",p+Vector3(-1.25,2.0,-1.98),Vector3(0.75,0.78,0.12),Color("#f5c879"))
  _box("Janela iluminada",p+Vector3(1.25,2.0,-1.98),Vector3(0.75,0.78,0.12),Color("#f5c879"))
  if i==4:
   _box("Placa da estalagem",p+Vector3(0,2.75,-2.08),Vector3(2.0,0.55,0.16),Color("#c59a5a"))
 var well_y:=_terrain_height(terrain_noise,25.0,16.0)
 var well:=MeshInstance3D.new()
 var well_mesh:=CylinderMesh.new()
 well_mesh.top_radius=1.05
 well_mesh.bottom_radius=1.15
 well_mesh.height=1.1
 well.mesh=well_mesh
 well.position=Vector3(25.0,well_y+0.55,16.0)
 well.material_override=_mat(Color("#7b8183"),0.9)
 add_child(well)
 var water:=MeshInstance3D.new()
 var water_mesh:=CylinderMesh.new()
 water_mesh.top_radius=0.82
 water_mesh.bottom_radius=0.82
 water_mesh.height=0.06
 water.mesh=water_mesh
 water.position=Vector3(25.0,well_y+0.9,16.0)
 water.material_override=_mat(Color("#62b8d1"),0.2,true)
 add_child(water)
 for p in [Vector3(17,0,15),Vector3(33,0,15),Vector3(25,0,27)]:
  p.y=_terrain_height(terrain_noise,p.x,p.z)
  var lamp:=OmniLight3D.new()
  lamp.position=p+Vector3(0,3.0,0)
  lamp.light_color=Color("#ffc77c")
  lamp.light_energy=1.1
  lamp.omni_range=7.0
  add_child(lamp)
  _box("Poste de lampião",p+Vector3(0,1.45,0),Vector3(0.16,2.9,0.16),Color("#493a2d"))
  _add_sphere(self,p+Vector3(0,2.95,0),0.22,Color("#ffd08a"))

func _build_cave() -> void:
 # Gruta dos Ecos, cenário da missão principal.
 var p:=Vector3(-34.0,0,-13.0)
 p.y=_terrain_height(terrain_noise,p.x,p.z)
 _box("Maciço de rocha da gruta",p+Vector3(0,2.8,0),Vector3(11.0,6.0,3.0),Color("#343943"))
 _box("Entrada sombria da gruta",p+Vector3(0,1.7,-1.58),Vector3(4.4,3.7,0.18),Color("#080e19"))
 for side in [-1.0,1.0]:
  var pillar:=MeshInstance3D.new()
  var pm:=CylinderMesh.new()
  pm.top_radius=0.45
  pm.bottom_radius=0.82
  pm.height=4.2
  pillar.mesh=pm
  pillar.position=p+Vector3(side*2.5,2.1,-1.75)
  pillar.material_override=_mat(Color("#68717b"),0.95)
  add_child(pillar)
  _box("Runas da gruta",p+Vector3(side*2.5,2.2,-1.9),Vector3(0.2,1.2,0.08),Color("#75dfff"))

func _build_ancient_ruins() -> void:
 var center:=Vector3(-27.0,0,25.0)
 center.y=_terrain_height(terrain_noise,center.x,center.z)
 _box("Pátio das ruínas",center+Vector3(0,0.08,0),Vector3(13.0,0.16,11.0),Color("#77796d"))
 for i in range(6):
  var angle:=TAU*float(i)/6.0
  var pillar:=MeshInstance3D.new()
  var pm:=CylinderMesh.new()
  pm.top_radius=0.32
  pm.bottom_radius=0.52
  pm.height=4.4
  pillar.mesh=pm
  pillar.position=center+Vector3(cos(angle)*5.0,2.2,sin(angle)*4.0)
  pillar.rotation.z=randf_range(-0.08,0.08)
  pillar.material_override=_mat(Color("#858a8a"),0.96)
  add_child(pillar)
  _box("Topo quebrado da coluna",pillar.position+Vector3(0,2.1,0),Vector3(1.2,0.32,1.2),Color("#a1a39a"))

func _crystal(p:Vector3) -> void:
 var c:=MeshInstance3D.new()
 var prism:=PrismMesh.new()
 prism.size=Vector3(1.6,3.8,1.3)
 c.mesh=prism
 p.y = _terrain_height(terrain_noise, p.x, p.z) + 1.4
 c.position=p
 c.rotation_degrees=Vector3(0,25,42)
 c.material_override=_mat(Color("#75dfff"),0.2,true)
 add_child(c)
 var light:=OmniLight3D.new()
 light.position=p
 light.light_color=Color("#75dfff")
 light.light_energy=3
 light.omni_range=10
 add_child(light)

func _create_detail_texture()->void:
 var noise:=FastNoiseLite.new()
 noise.noise_type=FastNoiseLite.TYPE_SIMPLEX
 noise.frequency=0.045
 noise.fractal_octaves=4
 detail_texture=NoiseTexture2D.new()
 detail_texture.width=128
 detail_texture.height=128
 detail_texture.seamless=true
 detail_texture.noise=noise

func _mat(c:Color,r:=0.75,glow:=false) -> StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=c
 m.roughness=r
 m.metallic=0.08 if r<0.4 else 0.0
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 if glow:
  m.emission_enabled=true
  m.emission=c
  m.emission_energy_multiplier=1.4
 return m

func _build_hero() -> void:
 hero=CharacterBody3D.new()
 hero.name="Herói"
 hero.position=Vector3(0,-0.05,5)
 var cs:=CollisionShape3D.new()
 var cap:=CapsuleShape3D.new()
 cap.radius=0.42
 cap.height=1.9
 cs.shape=cap
 cs.position.y=0.95
 hero.add_child(cs)
 _apply_class_appearance()
 add_child(hero)

func _character_model(parent:Node3D,armor:Color,cape:Color,skin:Color) -> void:
 _add_capsule(parent,Vector3(0,1.02,0),0.36,1.12,armor)
 _add_sphere(parent,Vector3(0,1.72,0),0.29,skin)
 # Cabelo e proteção da cabeça
 var hair:=_add_sphere(parent,Vector3(0,1.91,0.025),0.30,Color("#342b32"))
 hair.scale=Vector3(1.0,0.62,1.0)
 _add_box_mesh(parent,Vector3(0,1.49,0),Vector3(0.76,0.16,0.48),Color("#c29a58"))
 # Peitoral em camadas, ombreiras e detalhes metálicos
 _add_box_mesh(parent,Vector3(0,1.12,-0.015),Vector3(0.68,0.58,0.34),armor.lightened(0.13))
 _add_sphere(parent,Vector3(-0.39,1.38,0),0.19,armor.lightened(0.25))
 _add_sphere(parent,Vector3(0.39,1.38,0),0.19,armor.lightened(0.25))
 _add_box_mesh(parent,Vector3(0,1.02,-0.20),Vector3(0.30,0.30,0.08),Color("#d7b36e"))
 _add_box_mesh(parent,Vector3(0,0.77,0),Vector3(0.66,0.13,0.36),Color("#b68a4c"))
 # Olhos, sobrancelhas e nariz
 _add_sphere(parent,Vector3(-0.105,1.76,-0.255),0.035,Color("#211d29"))
 _add_sphere(parent,Vector3(0.105,1.76,-0.255),0.035,Color("#211d29"))
 _add_box_mesh(parent,Vector3(0,1.70,-0.285),Vector3(0.07,0.10,0.06),skin.darkened(0.12))
 # Braços articulados, manoplas e luvas
 _add_capsule(parent,Vector3(-0.48,1.08,0),0.13,0.62,armor.darkened(0.12))
 _add_capsule(parent,Vector3(0.48,1.08,0),0.13,0.62,armor.darkened(0.12))
 _add_sphere(parent,Vector3(-0.49,0.72,-0.015),0.15,Color("#c29a58"))
 _add_sphere(parent,Vector3(0.49,0.72,-0.015),0.15,Color("#c29a58"))
 # Pernas, joelheiras e botas
 _add_capsule(parent,Vector3(-0.19,0.43,0),0.15,0.62,armor.darkened(0.20))
 _add_capsule(parent,Vector3(0.19,0.43,0),0.15,0.62,armor.darkened(0.20))
 _add_sphere(parent,Vector3(-0.19,0.25,-0.035),0.14,Color("#c29a58"))
 _add_sphere(parent,Vector3(0.19,0.25,-0.035),0.14,Color("#c29a58"))
 _add_box_mesh(parent,Vector3(-0.19,0.12,-0.12),Vector3(0.30,0.22,0.48),Color("#302b34"))
 _add_box_mesh(parent,Vector3(0.19,0.12,-0.12),Vector3(0.30,0.22,0.48),Color("#302b34"))
 # Capa com volume e borda dourada
 _add_box_mesh(parent,Vector3(0,0.98,0.31),Vector3(0.82,1.12,0.12),cape)
 _add_box_mesh(parent,Vector3(0,0.43,0.385),Vector3(0.72,0.08,0.035),Color("#d4ad68"))
 # Espada com lâmina, guarda e cabo separados
 _add_box_mesh(parent,Vector3(0.66,1.02,-0.10),Vector3(0.095,1.05,0.075),Color("#dbe8f2"))
 _add_box_mesh(parent,Vector3(0.66,0.50,-0.10),Vector3(0.34,0.09,0.12),Color("#d5aa59"))
 _add_box_mesh(parent,Vector3(0.66,0.30,-0.10),Vector3(0.11,0.34,0.11),Color("#49354a"))

func _add_sphere(parent:Node3D,p:Vector3,r:float,c:Color)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 var mesh:=SphereMesh.new()
 mesh.radius=r
 mesh.height=r*2.0
 mesh.radial_segments=16
 mesh.rings=10
 node.mesh=mesh
 node.position=p
 node.material_override=_mat(c,0.68)
 parent.add_child(node)
 return node

func _add_capsule(parent:Node3D,p:Vector3,r:float,h:float,c:Color)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 var mesh:=CapsuleMesh.new()
 mesh.radius=r
 mesh.height=h
 mesh.radial_segments=12
 mesh.rings=6
 node.mesh=mesh
 node.position=p
 node.material_override=_mat(c,0.72)
 parent.add_child(node)
 return node

func _add_box_mesh(parent:Node3D,p:Vector3,s:Vector3,c:Color)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=s
 node.mesh=mesh
 node.position=p
 node.material_override=_mat(c,0.58)
 parent.add_child(node)
 return node
func _apply_class_appearance() -> void:
 if not is_instance_valid(hero):
  return
 if is_instance_valid(hero_visual):
  hero_visual.queue_free()
 var model_path := "res://assets/characters/knight.glb"
 if selected_class == "Mago":
  model_path = "res://assets/characters/wizard.glb"
 elif selected_class == "Assassino":
  model_path = "res://assets/characters/pirate.glb"
 var packed := load(model_path) as PackedScene
 if packed:
  hero_visual = packed.instantiate() as Node3D
  hero_visual.name = "Modelo 3D - " + selected_class
  hero_visual.scale = Vector3(0.92, 0.92, 0.92)
  hero.add_child(hero_visual)
  _play_character_animation(hero_visual, "idle")
 else:
  var armor:Color = Color("#263c68")
  var cape:Color = Color("#a73d55")
  var skin:Color = Color("#f0c6a4")
  if selected_class == "Mago":
   armor=Color("#39265f")
   cape=Color("#815bd0")
  elif selected_class == "Assassino":
   armor=Color("#202735")
   cape=Color("#a52f4c")
  _character_model(hero,armor,cape,skin)

func _play_character_animation(model:Node3D, clip:String) -> void:
 if not is_instance_valid(model):
  return
 var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
 if not player:
  return
 if not player.has_animation(clip):
  clip = "idle"
 if player.has_animation(clip):
  var animation := player.get_animation(clip)
  if clip in ["idle", "walk", "run", "fall", "cheer", "dance"]:
   animation.loop_mode = Animation.LOOP_LINEAR
  if player.current_animation != clip:
   player.play(clip)


func _build_enemy() -> void:
 if is_instance_valid(enemy):
  enemy.queue_free()
 enemy_is_boss=false
 enemy_hp_max=100
 enemy_hp=enemy_hp_max
 enemy_alive=true
 enemy=CharacterBody3D.new()
 enemy.position=Vector3(2,-0.05,-7)
 var cs:=CollisionShape3D.new()
 var cap:=CapsuleShape3D.new()
 cap.radius=0.7
 cap.height=2.2
 cs.shape=cap
 cs.position.y=1.1
 enemy.add_child(cs)
 var packed := load("res://assets/characters/zombie.glb") as PackedScene
 if packed:
  enemy_visual = packed.instantiate() as Node3D
  enemy_visual.name = "Modelo 3D - Guardião Corrompido"
  enemy_visual.scale = Vector3(0.95, 0.95, 0.95)
  enemy.add_child(enemy_visual)
  _play_character_animation(enemy_visual, "idle")
 else:
  var body:=MeshInstance3D.new()
  var bm:=CapsuleMesh.new()
  bm.radius=0.72
  bm.height=2.2
  body.mesh=bm
  body.position.y=1.1
  body.material_override=_mat(Color("#456c63"))
  enemy.add_child(body)
 add_child(enemy)

func _build_camera() -> void:
 cam_pivot=Node3D.new()
 add_child(cam_pivot)
 cam=Camera3D.new()
 cam.position=Vector3(0,4.8,10)
 cam.rotation_degrees=Vector3(-20,0,0)
 cam.fov=66
 cam.current=true
 cam_pivot.add_child(cam)
 cam_pivot.global_position=hero.global_position+Vector3(0,1.5,0)

func _build_ui() -> void:
 ui=CanvasLayer.new()
 add_child(ui)
 lobby=Control.new()
 lobby.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 ui.add_child(lobby)
 hud=Control.new()
 hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 hud.visible=false
 ui.add_child(hud)

func _show_title() -> void:
 _clear(lobby)
 var backdrop := TextureRect.new()
 backdrop.texture = load("res://assets/cover.svg") as Texture2D
 backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
 lobby.add_child(backdrop)
 var shade:=ColorRect.new()
 shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 shade.color=Color(0.015,0.025,0.06,0.42)
 lobby.add_child(shade)
 var title:=Label.new()
 title.text="LENDAS DE AETHER"
 title.set_anchors_preset(Control.PRESET_CENTER_TOP)
 title.position=Vector2(-330,36)
 title.size=Vector2(660,110)
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 title.add_theme_font_size_override("font_size",58)
 title.add_theme_color_override("font_color",Color("#fff1d6"))
 title.add_theme_color_override("font_shadow_color",Color("#172c5b"))
 title.add_theme_constant_override("shadow_offset_x",4)
 title.add_theme_constant_override("shadow_offset_y",5)
 lobby.add_child(title)
 var subtitle:=Label.new()
 subtitle.text="AS LENDAS DESPERTAM SOB AS FLORES DE AETHER"
 subtitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
 subtitle.position=Vector2(-380,142)
 subtitle.size=Vector2(760,45)
 subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 subtitle.add_theme_font_size_override("font_size",20)
 subtitle.add_theme_color_override("font_color",Color("#ffe4bd"))
 lobby.add_child(subtitle)
 var action_text:="CONTINUAR JORNADA" if save_exists else "INICIAR JORNADA"
 var play:=_ornate_button(lobby,action_text,Vector2(-190,-85),Vector2(380,86),Color("#b9853f"))
 play.set_anchors_preset(Control.PRESET_CENTER)
 play.position=Vector2(-190,-43)
 play.pressed.connect(_show_lobby)
 var footer:=Label.new()
 footer.text="UM MUNDO DE MAGIA • CORAGEM • DESTINO"
 footer.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
 footer.position=Vector2(-300,-52)
 footer.size=Vector2(600,32)
 footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 footer.add_theme_font_size_override("font_size",15)
 footer.add_theme_color_override("font_color",Color("#f6d9aa"))
 lobby.add_child(footer)

func _show_lobby() -> void:
 _clear(lobby)
 var backdrop := TextureRect.new()
 backdrop.texture = load("res://assets/cover.svg") as Texture2D
 backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
 lobby.add_child(backdrop)
 var shade:=ColorRect.new()
 shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 shade.color=Color(0.015,0.025,0.07,0.78)
 lobby.add_child(shade)
 var heading:=Label.new()
 heading.text="ESCOLHA SUA CLASSE"
 heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
 heading.position=Vector2(-390,18)
 heading.size=Vector2(780,72)
 heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 heading.add_theme_font_size_override("font_size",42)
 heading.add_theme_color_override("font_color",Color("#fff0d5"))
 lobby.add_child(heading)
 var hint:=Label.new()
 hint.text="Cada herói trilha um destino diferente."
 hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
 hint.position=Vector2(-300,88)
 hint.size=Vector2(600,34)
 hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 hint.add_theme_font_size_override("font_size",17)
 hint.add_theme_color_override("font_color",Color("#e5d6ee"))
 lobby.add_child(hint)
 var row:=HBoxContainer.new()
 row.set_anchors_preset(Control.PRESET_CENTER)
 row.position=Vector2(-555,-72)
 row.size=Vector2(1110,400)
 row.add_theme_constant_override("separation",22)
 lobby.add_child(row)
 for n in ["Guerreiro","Mago","Assassino"]:
  var card:=PanelContainer.new()
  card.custom_minimum_size=Vector2(355,385)
  card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  card.add_theme_stylebox_override("panel",_panel_style(Color(0.045,0.06,0.12,0.96),CLASSES[n].accent))
  row.add_child(card)
  var col:=VBoxContainer.new()
  col.add_theme_constant_override("separation",10)
  card.add_child(col)
  var portrait:=TextureRect.new()
  var portrait_path:="res://assets/classes/guerreiro.svg"
  if n=="Mago":
   portrait_path="res://assets/classes/mago.svg"
  elif n=="Assassino":
   portrait_path="res://assets/classes/assassino.svg"
  portrait.texture=load(portrait_path) as Texture2D
  portrait.custom_minimum_size=Vector2(320,168)
  portrait.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
  col.add_child(portrait)
  var name:=Label.new()
  name.text=n.to_upper()
  name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  name.add_theme_font_size_override("font_size",28)
  name.add_theme_color_override("font_color",Color("#fff0d5"))
  col.add_child(name)
  var desc:=Label.new()
  desc.text=CLASSES[n].desc
  desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  desc.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  desc.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  desc.custom_minimum_size.y=82
  desc.add_theme_font_size_override("font_size",16)
  desc.add_theme_color_override("font_color",Color("#e4e1ec"))
  col.add_child(desc)
  var choose:=_ornate_button(card,"ESCOLHER",Vector2.ZERO,Vector2(280,58),CLASSES[n].accent)
  choose.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  choose.pressed.connect(func(): _select_class(n))
 var back:=_ornate_button(lobby,"VOLTAR",Vector2(26,-74),Vector2(150,52),Color("#687b9e"))
 back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
 back.position=Vector2(26,-74)
 back.pressed.connect(_show_title)

func _select_class(n:String) -> void:
 selected_class=n
 _apply_class_appearance()
 _save_progress()
 _start_game()

func _start_game() -> void:
 in_game=true
 lobby.visible=false
 hud.visible=true
 skill_cooldown=0.0
 _build_hud()
 hero.global_position=Vector3(0,-0.05,5)
 if is_instance_valid(enemy):
  enemy.queue_free()
 if quest_complete:
  enemy_alive=false
  enemy_hp=0
  enemy_hp_max=1
 elif defeated_count>0:
  _spawn_next_creature()
 else:
  _build_enemy()
 _save_progress()
 _notify("Elyra: vença cinco sentinelas e derrote o Guardião da Gruta dos Ecos.")

func _build_hud() -> void:
 _clear(hud)
 bag_panel=null
 bag_summary=null
 var top:=PanelContainer.new()
 top.position=Vector2(18,14)
 top.size=Vector2(330,105)
 top.add_theme_stylebox_override("panel",_panel_style(DARK,GOLD))
 hud.add_child(top)
 var v:=VBoxContainer.new()
 v.add_theme_constant_override("separation",4)
 top.add_child(v)
 class_label=Label.new()
 class_label.text="✦ "+selected_class.to_upper()+"  •  NÍVEL "+str(level)
 class_label.add_theme_font_size_override("font_size",19)
 class_label.add_theme_color_override("font_color",Color("#fff0d4"))
 v.add_child(class_label)
 hp_bar=ProgressBar.new()
 hp_bar.max_value=100
 hp_bar.value=hp
 hp_bar.custom_minimum_size.y=18
 hp_bar.show_percentage=false
 hp_bar.add_theme_stylebox_override("fill",_flat(Color("#d64c64")))
 v.add_child(hp_bar)
 info_label=Label.new()
 info_label.add_theme_font_size_override("font_size",14)
 info_label.add_theme_color_override("font_color",Color("#f4dfbd"))
 v.add_child(info_label)
 var bag:=_ornate_button(hud,"BOLSA",Vector2.ZERO,Vector2(140,52),Color("#8a6db1"))
 bag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 bag.position=Vector2(-160,16)
 bag.pressed.connect(_toggle_bag)
 var mission:=Label.new()
 mission.text="MISSÃO  •  DERROTE CINCO SENTINELAS E O GUARDIÃO"
 mission.set_anchors_preset(Control.PRESET_CENTER_TOP)
 mission.position=Vector2(-300,18)
 mission.size=Vector2(600,38)
 mission.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 mission.add_theme_font_size_override("font_size",18)
 mission.add_theme_color_override("font_color",Color("#fff0cf"))
 hud.add_child(mission)
 var enemy_panel:=VBoxContainer.new()
 enemy_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
 enemy_panel.position=Vector2(-180,62)
 enemy_panel.size=Vector2(360,42)
 hud.add_child(enemy_panel)
 enemy_name_label=Label.new()
 enemy_name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 enemy_name_label.add_theme_font_size_override("font_size",15)
 enemy_name_label.add_theme_color_override("font_color",Color("#ffe5cb"))
 enemy_panel.add_child(enemy_name_label)
 enemy_hp_bar=ProgressBar.new()
 enemy_hp_bar.max_value=enemy_hp_max
 enemy_hp_bar.value=enemy_hp
 enemy_hp_bar.custom_minimum_size.y=12
 enemy_hp_bar.show_percentage=false
 enemy_hp_bar.add_theme_stylebox_override("fill",_flat(Color("#b74755")))
 enemy_panel.add_child(enemy_hp_bar)
 var attack:=_ornate_button(hud,"ATACAR",Vector2.ZERO,Vector2(135,76),Color("#a63f52"))
 attack.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
 attack.position=Vector2(-155,-110)
 attack.pressed.connect(_attack)
 var skill:=_ornate_button(hud,CLASSES[selected_class].skill.to_upper(),Vector2.ZERO,Vector2(145,68),CLASSES[selected_class].accent)
 skill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
 skill.position=Vector2(-310,-195)
 skill.pressed.connect(_skill)
 var talk:=_ornate_button(hud,"FALAR",Vector2.ZERO,Vector2(125,58),Color("#4b8eaa"))
 talk.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
 talk.position=Vector2(26,-92)
 talk.pressed.connect(_talk_elyra)
 var potion:=_ornate_button(hud,"POÇÃO x"+str(potions),Vector2.ZERO,Vector2(135,68),Color("#39876c"))
 potion.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
 potion.position=Vector2(-155,-198)
 potion.pressed.connect(_potion)
 var pad:=Label.new()
 pad.text="◉"
 pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
 pad.position=Vector2(50,-190)
 pad.size=Vector2(150,150)
 pad.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 pad.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 pad.add_theme_font_size_override("font_size",74)
 pad.add_theme_color_override("font_color",Color(0.9,0.93,1,0.28))
 hud.add_child(pad)
 move_pad=pad
 var help:=Label.new()
 help.text="TOQUE E ARRASTE AQUI PARA ANDAR"
 help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
 help.position=Vector2(24,-24)
 help.size=Vector2(330,22)
 help.add_theme_font_size_override("font_size",12)
 help.add_theme_color_override("font_color",Color("#f7e9d5"))
 hud.add_child(help)

func _toggle_bag()->void:
 if not is_instance_valid(bag_panel):
  bag_panel=PanelContainer.new()
  bag_panel.set_anchors_preset(Control.PRESET_CENTER)
  bag_panel.position=Vector2(-300,-205)
  bag_panel.size=Vector2(600,410)
  bag_panel.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.045,0.09,0.98),GOLD))
  hud.add_child(bag_panel)
  var col:=VBoxContainer.new()
  col.add_theme_constant_override("separation",12)
  bag_panel.add_child(col)
  var heading:=Label.new()
  heading.text="MOCHILA E EQUIPAMENTO"
  heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  heading.add_theme_font_size_override("font_size",25)
  heading.add_theme_color_override("font_color",Color("#ffe7bd"))
  col.add_child(heading)
  bag_summary=Label.new()
  bag_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  bag_summary.custom_minimum_size=Vector2(540,190)
  bag_summary.add_theme_font_size_override("font_size",17)
  bag_summary.add_theme_color_override("font_color",Color("#e8e4ef"))
  col.add_child(bag_summary)
  var upgrade:=_ornate_button(col,"FORJAR ARMA (120 MOEDAS)",Vector2.ZERO,Vector2(530,54),Color("#bf934e"))
  upgrade.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  upgrade.pressed.connect(_upgrade_weapon)
  var close:=_ornate_button(col,"FECHAR",Vector2.ZERO,Vector2(530,48),Color("#61738e"))
  close.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  close.pressed.connect(func(): bag_panel.visible=false)
 bag_panel.visible=not bag_panel.visible
 _refresh_bag()

func _refresh_bag()->void:
 if not is_instance_valid(bag_summary):
  return
 var quest_text:="Concluída — retorne a Elyra." if quest_complete else "Derrote 5 sentinelas e vença o Guardião da Gruta."
 bag_summary.text="MOEDAS: "+str(gold)+"\nFRAGMENTOS DE AETHER: "+str(aether_shards)+"\nPOÇÕES: "+str(potions)+"\n\nARMA: Lâmina do Vale  •  Poder adicional: +"+str(weapon_power)+"\nARMADURA: Couraça do Viajante  •  Defesa: "+str(armor_rating)+"\n\nMISSÃO: "+quest_text+"\nNÍVEL "+str(level)+"  •  EXPERIÊNCIA "+str(xp)+"/100"

func _upgrade_weapon()->void:
 if gold<120:
  _notify("Você precisa de 120 moedas para forjar a arma.")
  return
 gold-=120
 weapon_power+=8
 armor_rating=mini(12,armor_rating+2)
 _save_progress()
 _refresh_bag()
 _notify("Equipamento aprimorado! +8 de poder e +2 de defesa.")

func _ornate_button(parent:Control,txt:String,pos:Vector2,sz:Vector2,accent:Color)->Button:
 var b:=Button.new()
 b.text=txt
 b.position=pos
 b.size=sz
 b.add_theme_font_size_override("font_size",22)
 b.add_theme_color_override("font_color",Color("#fff3dc"))
 b.add_theme_stylebox_override("normal",_panel_style(Color(0.10,0.10,0.17,0.96),accent))
 b.add_theme_stylebox_override("hover",_panel_style(Color(0.18,0.15,0.19,0.98),accent.lightened(0.15)))
 b.add_theme_stylebox_override("pressed",_panel_style(Color(0.22,0.13,0.14,1),accent.darkened(0.15)))
 parent.add_child(b)
 return b

func _panel_style(c:Color,edge:Color)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=c
 s.border_color=edge
 s.set_border_width_all(3)
 s.set_corner_radius_all(15)
 s.set_content_margin_all(12)
 return s

func _clear(node:Node)->void:
 for child in node.get_children(): child.queue_free()

func _attack()->void:
 if not enemy_alive: _notify("O Guardião caiu. Siga até o Cristal brilhante."); return
 if hero.global_position.distance_to(enemy.global_position)>4.5: _notify("Aproxime-se do Guardião para atacar."); return
 hero_action_timer = 0.75
 _play_character_animation(hero_visual, "sword_slash" if selected_class != "Mago" else "punch")
 _damage(30)

func _skill()->void:
 if skill_cooldown>0.0:
  _notify("Habilidade recarregando: "+str(int(ceil(skill_cooldown)))+"s.")
  return
 if not enemy_alive: _notify("O caminho até o Cristal está livre."); return
 if hero.global_position.distance_to(enemy.global_position)>9.0: _notify("Chegue mais perto para lançar a habilidade."); return
 hero_action_timer=0.95
 skill_cooldown=5.0
 _play_character_animation(hero_visual,"shoot" if selected_class=="Mago" else "sword_slash")
 _damage(int(CLASSES[selected_class].damage))
 _notify(CLASSES[selected_class].skill+"! Recarrega em 5 segundos.")

func _damage(value:int)->void:
 var was_boss:=enemy_is_boss
 enemy_hp=maxi(0,enemy_hp-maxi(1,value+weapon_power))
 if enemy_hp==0:
  enemy_alive=false
  if is_instance_valid(enemy):
   enemy.queue_free()
  xp+=180 if was_boss else 35
  gold+=320 if was_boss else 18
  if was_boss:
   quest_complete=true
   aether_shards+=3
   potions+=2
   _notify("GUARDIÃO DERROTADO! Você recebeu 3 Fragmentos de Aether e 320 moedas. Volte a Elyra.")
  else:
   defeated_count+=1
   if defeated_count<5:
    _spawn_next_creature()
    _notify("Sentinela derrotada! "+str(defeated_count)+"/5. Continue pela floresta.")
   else:
    _spawn_next_creature()
    _notify("As cinco sentinelas caíram. O Guardião despertou na Gruta dos Ecos!")
  while xp>=100:
   xp-=100
   level+=1
   hp=mini(100,hp+20)
   gold+=25
  _save_progress()
 else:
  _notify("Acerto! Energia do inimigo: "+str(enemy_hp)+"/"+str(enemy_hp_max))

func _spawn_next_creature()->void:
 enemy=CharacterBody3D.new()
 enemy_alive=true
 enemy_is_boss=defeated_count>=5
 var spawn:Vector3
 if enemy_is_boss:
  spawn=Vector3(-34.0,_terrain_height(terrain_noise,-34.0,-13.0),-13.0)
  enemy.name="Guardião da Gruta dos Ecos"
  enemy_hp_max=420
 else:
  var spots:Array[Vector2]=[Vector2(-7,-10),Vector2(7,-14),Vector2(-9,-22),Vector2(8,-25),Vector2(-18,8)]
  var spawn_index:=maxi(0,defeated_count-1)%spots.size()
  var p:Vector2=spots[spawn_index]
  spawn=Vector3(p.x,_terrain_height(terrain_noise,p.x,p.y),p.y)
  if defeated_count%2==1:
   enemy.name="Saqueador das Ruínas"
  else:
   enemy.name="Caçador Corrompido"
  enemy_hp_max=100+defeated_count*22
 enemy.position=spawn
 var cs:=CollisionShape3D.new()
 var cap:=CapsuleShape3D.new()
 cap.radius=0.72 if enemy_is_boss else 0.62
 cap.height=2.4 if enemy_is_boss else 2.0
 cs.shape=cap
 cs.position.y=1.2 if enemy_is_boss else 1.0
 enemy.add_child(cs)
 var enemy_model_path:="res://assets/characters/zombie.glb"
 if enemy_is_boss:
  enemy_model_path="res://assets/characters/knight.glb"
 elif defeated_count%2==1:
  enemy_model_path="res://assets/characters/pirate.glb"
 elif defeated_count>0:
  enemy_model_path="res://assets/characters/hero.glb"
 var packed:=load(enemy_model_path) as PackedScene
 if packed:
  enemy_visual=packed.instantiate() as Node3D
  enemy_visual.name="Modelo 3D - "+enemy.name
  enemy_visual.scale=Vector3(1.55,1.55,1.55) if enemy_is_boss else Vector3(0.9,0.9,0.9)
  enemy.add_child(enemy_visual)
  _play_character_animation(enemy_visual,"idle")
 else:
  var body:=MeshInstance3D.new()
  var mesh:=CapsuleMesh.new()
  mesh.radius=0.72 if enemy_is_boss else 0.62
  mesh.height=2.4 if enemy_is_boss else 2.0
  body.mesh=mesh
  body.position.y=1.2 if enemy_is_boss else 1.0
  body.material_override=_mat(Color("#283d4d") if enemy_is_boss else Color("#456c63"),0.5,true)
  enemy.add_child(body)
 if enemy_is_boss:
  for side in [-1.0,1.0]:
   var horn:=MeshInstance3D.new()
   var horn_mesh:=CylinderMesh.new()
   horn_mesh.top_radius=0.025
   horn_mesh.bottom_radius=0.22
   horn_mesh.height=1.45
   horn.mesh=horn_mesh
   horn.position=Vector3(side*0.48,2.65,0.02)
   horn.rotation.z=deg_to_rad(-side*36.0)
   horn.material_override=_mat(Color("#201c2b"),0.45)
   enemy.add_child(horn)
   var shard:=MeshInstance3D.new()
   var shard_mesh:=PrismMesh.new()
   shard_mesh.size=Vector3(0.48,0.95,0.48)
   shard.mesh=shard_mesh
   shard.position=Vector3(side*0.82,1.8,-0.12)
   shard.rotation.z=deg_to_rad(side*25.0)
   shard.material_override=_mat(Color("#65d9ec"),0.2,true)
   enemy.add_child(shard)
  var boss_aura:=OmniLight3D.new()
  boss_aura.position=Vector3(0,1.6,0)
  boss_aura.light_color=Color("#42c6dd")
  boss_aura.light_energy=1.5
  boss_aura.omni_range=6.5
  enemy.add_child(boss_aura)
 add_child(enemy)
 enemy_hp=enemy_hp_max
 enemy_attack_timer=0.9

func _build_elyra()->void:
 elyra=Node3D.new()
 elyra.name="Guardiã Elyra"
 elyra.position=Vector3(-4,-0.05,4)
 var packed := load("res://assets/characters/princess.glb") as PackedScene
 if packed:
  elyra_visual = packed.instantiate() as Node3D
  elyra_visual.name = "Modelo 3D - Elyra"
  elyra_visual.scale = Vector3(0.9, 0.9, 0.9)
  elyra.add_child(elyra_visual)
  _play_character_animation(elyra_visual, "idle")
 else:
  var body:=MeshInstance3D.new()
  var capsule:=CapsuleMesh.new()
  capsule.radius=0.38
  capsule.height=1.65
  body.mesh=capsule
  body.position.y=0.95
  body.material_override=_mat(Color("#6e9b9a"),0.45,true)
  elyra.add_child(body)
  var head:=MeshInstance3D.new()
  var sphere:=SphereMesh.new()
  sphere.radius=0.28
  head.mesh=sphere
  head.position.y=2.0
  head.material_override=_mat(Color("#f0c9a7"))
  elyra.add_child(head)
 var aura:=OmniLight3D.new()
 aura.position=Vector3(0,1.4,0)
 aura.light_color=Color("#8ee8dc")
 aura.light_energy=1.1
 aura.omni_range=5
 elyra.add_child(aura)
 add_child(elyra)

func _talk_elyra()->void:
 if not is_instance_valid(elyra) or hero.global_position.distance_to(elyra.global_position)>5.5:
  _notify("Aproxime-se da Guardiã Elyra para conversar.")
  return
 if quest_complete:
  gold+=150
  xp+=250
  potions+=3
  while xp>=100:
   xp-=100
   level+=1
   hp=mini(100,hp+20)
  quest_complete=false
  defeated_count=0
  _spawn_next_creature()
  _save_progress()
  _notify("Elyra: O Vale está livre! Recompensa: 150 moedas, 250 XP e 3 poções. Uma nova expedição começa!")
 else:
  _notify("Elyra: Vença cinco sentinelas e o Guardião da Gruta dos Ecos.")

func _potion()->void:
 if potions<=0: _notify("Você não tem poções."); return
 if hp>=100: _notify("Sua vida está cheia."); return
 potions-=1
 hp=mini(100,hp+42)
 _save_progress()
 _notify("Poção usada: +42 de vida.")

func _load_progress()->void:
 var config:=ConfigFile.new()
 var err:=config.load("user://lendas_de_aether.cfg")
 if err!=OK:
  save_exists=false
  return
 var stored_class:String=config.get_value("player","class","Guerreiro")
 if CLASSES.has(stored_class):
  selected_class=stored_class
 level=int(config.get_value("player","level",1))
 xp=int(config.get_value("player","xp",0))
 hp=int(config.get_value("player","hp",100))
 potions=int(config.get_value("player","potions",4))
 gold=int(config.get_value("player","gold",0))
 aether_shards=int(config.get_value("player","aether_shards",0))
 weapon_power=int(config.get_value("player","weapon_power",0))
 armor_rating=int(config.get_value("player","armor_rating",0))
 defeated_count=int(config.get_value("quest","defeated",0))
 quest_complete=bool(config.get_value("quest","complete",false))
 save_exists=true

func _save_progress()->void:
 var config:=ConfigFile.new()
 config.set_value("player","class",selected_class)
 config.set_value("player","level",level)
 config.set_value("player","xp",xp)
 config.set_value("player","hp",hp)
 config.set_value("player","potions",potions)
 config.set_value("player","gold",gold)
 config.set_value("player","aether_shards",aether_shards)
 config.set_value("player","weapon_power",weapon_power)
 config.set_value("player","armor_rating",armor_rating)
 config.set_value("quest","defeated",defeated_count)
 config.set_value("quest","complete",quest_complete)
 if config.save("user://lendas_de_aether.cfg")==OK:
  save_exists=true

func _exit_tree()->void:
 _save_progress()

func _notify(msg:String)->void:
 if info_label:
  info_label.text=msg
  notice_timer=4.0

func _refresh_hud()->void:
 if hp_bar: hp_bar.value=hp
 if info_label and notice_timer<=0: info_label.text="Nível "+str(level)+" • XP "+str(xp)+"/100 • Criaturas "+str(defeated_count)+"/5 • Poções "+str(potions)
 if class_label: class_label.text="✦ "+selected_class.to_upper()+" • NÍVEL "+str(level)+" • "+str(gold)+" MOEDAS"
 if enemy_hp_bar:
  enemy_hp_bar.max_value=maxi(1,enemy_hp_max)
  enemy_hp_bar.value=enemy_hp
 if enemy_name_label:
  enemy_name_label.text=enemy.name if enemy_alive and is_instance_valid(enemy) else ("MISSÃO CONCLUÍDA" if quest_complete else "BOSQUE EM PAZ")
 if is_instance_valid(bag_panel) and bag_panel.visible:
  _refresh_bag()
 for child in hud.get_children():
  if child is Button and child.text.begins_with("POÇÃO"):
   child.text="POÇÃO x"+str(potions)

func _input(event:InputEvent)->void:
 if not in_game: return
 var size:=get_viewport().get_visible_rect().size
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed and event.position.x < size.x*0.42 and event.position.y > size.y*0.38:
   move_touch=0
   _update_joystick(event.position)
  elif not event.pressed:
   move_touch=-1
   joystick=Vector2.ZERO
 elif event is InputEventMouseMotion and move_touch==0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
  _update_joystick(event.position)
 elif event is InputEventScreenTouch:
  if event.pressed:
   if event.position.x < size.x*0.42 and event.position.y > size.y*0.38:
    move_touch=event.index
    _update_joystick(event.position)
   else:
    look_touch=event.index
    last_look=event.position
  else:
   if event.index==move_touch: move_touch=-1; joystick=Vector2.ZERO
   if event.index==look_touch: look_touch=-1
 elif event is InputEventScreenDrag:
  if event.index==move_touch: _update_joystick(event.position)
  elif event.index==look_touch:
   var drag_delta: Vector2 = event.position-last_look
   cam_pivot.rotate_y(-drag_delta.x*0.006)
   cam.rotation.x=clamp(cam.rotation.x-drag_delta.y*0.003,-0.55,0.12)
   last_look=event.position

func _update_joystick(pos:Vector2)->void:
 # Read the actual rendered control rectangle. This stays correct on phones
 # with different aspect ratios, safe areas and canvas stretch settings.
 if not is_instance_valid(move_pad):
  joystick=Vector2.ZERO
  return
 var pad_rect:=move_pad.get_global_rect()
 var center:=pad_rect.get_center()
 var radius:=maxf(34.0,minf(pad_rect.size.x,pad_rect.size.y)*0.39)
 var delta:=pos-center
 if delta.length()<10.0:
  joystick=Vector2.ZERO
 else:
  joystick=(delta/radius).limit_length(1.0)

func _flat(color:Color)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=color
 s.set_corner_radius_all(9)
 return s
