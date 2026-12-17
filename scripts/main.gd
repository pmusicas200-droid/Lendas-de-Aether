extends Node3D

const HERO_SPEED := 6.0
const TURN_SPEED := 10.0
var hero: CharacterBody3D
var enemy: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var ui: CanvasLayer
var joystick := Vector2.ZERO
var touch_look := false
var last_touch := Vector2.ZERO
var hp := 100
var xp := 0
var level := 1
var potions := 3
var enemy_hp := 100
var enemy_alive := true
var chosen_class := "Guerreiro"
var class_data := {
    "Guerreiro": {"color": Color("d9a34e"), "skill": "Impacto", "damage": 55},
    "Mago": {"color": Color("75c8ff"), "skill": "Orbe Arcano", "damage": 70},
    "Arqueiro": {"color": Color("80d69a"), "skill": "Flecha Tripla", "damage": 48}
}
var hp_bar: ProgressBar
var enemy_bar: ProgressBar
var status_label: Label
var class_label: Label
var attack_button: Button
var skill_button: Button
var class_panel: PanelContainer
var world_time := 0.0

func _ready() -> void:
    _build_world()
    _build_hero()
    _build_enemy()
    _build_camera()
    _build_ui()
    _show_class_select()

func _process(delta: float) -> void:
    world_time += delta
    if is_instance_valid(enemy) and enemy_alive:
        enemy.rotation.y += delta * 0.45
        var d := hero.global_position.distance_to(enemy.global_position)
        if d < 2.5 and int(world_time * 2.0) % 3 == 0:
            pass
    if is_instance_valid(camera_pivot):
        camera_pivot.global_position = hero.global_position + Vector3(0, 1.25, 0)
    _update_hud()

func _physics_process(delta: float) -> void:
    if not is_instance_valid(hero):
        return
    var input_dir := joystick
    if Input.is_key_pressed(KEY_W): input_dir.y -= 1
    if Input.is_key_pressed(KEY_S): input_dir.y += 1
    if Input.is_key_pressed(KEY_A): input_dir.x -= 1
    if Input.is_key_pressed(KEY_D): input_dir.x += 1
    input_dir = input_dir.limit_length(1.0)
    var forward := -camera.global_basis.z
    forward.y = 0
    forward = forward.normalized()
    var right := camera.global_basis.x
    right.y = 0
    right = right.normalized()
    var direction := (right * input_dir.x + forward * -input_dir.y).normalized()
    hero.velocity.x = direction.x * HERO_SPEED
    hero.velocity.z = direction.z * HERO_SPEED
    if not hero.is_on_floor():
        hero.velocity.y -= 22.0 * delta
    else:
        hero.velocity.y = -0.1
    if direction.length() > 0.08:
        hero.rotation.y = lerp_angle(hero.rotation.y, atan2(direction.x, direction.z), TURN_SPEED * delta)
    hero.move_and_slide()
    if enemy_alive and hero.global_position.distance_to(enemy.global_position) < 1.55:
        hp = maxi(0, hp - int(delta * 4.0))
        if hp == 0:
            hp = 55
            hero.global_position = Vector3(0, 1, 4)
            _notify("Você foi resgatado pela Guardiã de Aether.")

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color("17385b")
    sky_mat.sky_horizon_color = Color("e6b88b")
    sky_mat.ground_bottom_color = Color("142a2b")
    sky_mat.ground_horizon_color = Color("9a876e")
    environment.sky = sky
    sky.sky_material = sky_mat
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("b8d5e8")
    environment.ambient_light_energy = 0.65
    env.environment = environment
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.35
    sun.shadow_enabled = true
    add_child(sun)

    _make_floor()
    _make_box("Trilha antiga", Vector3(0,0.02,0), Vector3(13,0.06,65), Color("a18a68"))
    _make_box("Plataforma do cristal", Vector3(0,0.08,-17), Vector3(9,0.18,9), Color("657c83"))
    for i in range(38):
        var angle := float(i) * TAU / 38.0
        var radius := 17.0 + float(i % 4) * 3.4
        _make_tree(Vector3(cos(angle)*radius,0,sin(angle)*radius))
    _make_ruin(Vector3(-8,0,-13))
    _make_ruin(Vector3(9,0,-21))
    _make_crystal(Vector3(0,1.5,-18))
    _make_box("Pedra do caminho", Vector3(5,0.5,-5), Vector3(2,1,2), Color("687a75"))

func _make_floor() -> void:
    var floor_body := StaticBody3D.new()
    var collision := CollisionShape3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = Vector3(100,1,100)
    collision.shape = floor_shape
    collision.position.y = -0.5
    floor_body.add_child(collision)
    add_child(floor_body)
    _make_box("Vale de Aether", Vector3(0,-0.5,0), Vector3(100,1,100), Color("426d54"))

func _make_box(label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.position = pos
    mesh.material_override = _mat(color, 0.9)
    mesh.name = label
    add_child(mesh)
    return mesh

func _make_tree(pos: Vector3) -> void:
    var trunk := MeshInstance3D.new()
    var cyl := CylinderMesh.new()
    cyl.top_radius = 0.22
    cyl.bottom_radius = 0.42
    cyl.height = 3.2
    trunk.mesh = cyl
    trunk.position = pos + Vector3(0,1.6,0)
    trunk.material_override = _mat(Color("65452f"))
    add_child(trunk)
    for j in range(3):
        var crown := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 1.5 - j * 0.18
        sphere.height = 2.6 - j * 0.25
        crown.mesh = sphere
        crown.position = pos + Vector3(0,3.3 + j*0.75,0)
        crown.material_override = _mat([Color("1c5945"),Color("24684b"),Color("2d7654")][j],0.8)
        add_child(crown)

func _make_ruin(pos: Vector3) -> void:
    for i in range(3):
        var pillar := MeshInstance3D.new()
        var box := BoxMesh.new()
        box.size = Vector3(0.65,4.5,0.75)
        pillar.mesh = box
        pillar.position = pos + Vector3(i*2.0,2.25,0)
        pillar.material_override = _mat(Color("87918c"))
        add_child(pillar)
    _make_box("Arco de ruína", pos + Vector3(2,4.25,0), Vector3(4.6,0.55,0.95), Color("a0a79d"))

func _make_crystal(pos: Vector3) -> void:
    var crystal := MeshInstance3D.new()
    var prism := PrismMesh.new()
    prism.size = Vector3(1.4,3.4,1.2)
    crystal.mesh = prism
    crystal.position = pos
    crystal.rotation_degrees = Vector3(0,20,45)
    crystal.material_override = _mat(Color("53dfff"),0.22, true)
    add_child(crystal)
    var glow := OmniLight3D.new()
    glow.position = pos
    glow.light_color = Color("48d9ff")
    glow.light_energy = 2.8
    glow.omni_range = 9
    add_child(glow)

func _mat(color: Color, rough := 0.72, emission := false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = rough
    if emission:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = 1.8
    return m

func _build_hero() -> void:
    hero = CharacterBody3D.new()
    hero.name = "Herói"
    hero.position = Vector3(0,1,5)
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.42
    capsule.height = 1.9
    shape.shape = capsule
    hero.add_child(shape)
    var body := MeshInstance3D.new()
    var body_mesh := CapsuleMesh.new()
    body_mesh.radius = 0.43
    body_mesh.height = 1.45
    body.mesh = body_mesh
    body.position.y = 0.95
    body.material_override = _mat(Color("304e86"))
    hero.add_child(body)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.34
    head.mesh = head_mesh
    head.position = Vector3(0,1.95,0)
    head.material_override = _mat(Color("f0c7a1"))
    hero.add_child(head)
    var hair := MeshInstance3D.new()
    var hair_mesh := SphereMesh.new()
    hair_mesh.radius = 0.36
    hair_mesh.height = 0.45
    hair.mesh = hair_mesh
    hair.position = Vector3(0,2.13,0.04)
    hair.material_override = _mat(Color("392a35"))
    hero.add_child(hair)
    var cape := MeshInstance3D.new()
    var cape_mesh := BoxMesh.new()
    cape_mesh.size = Vector3(0.9,1.15,0.12)
    cape.mesh = cape_mesh
    cape.position = Vector3(0,0.95,0.42)
    cape.material_override = _mat(Color("8f334e"))
    hero.add_child(cape)
    add_child(hero)

func _build_enemy() -> void:
    enemy = CharacterBody3D.new()
    enemy.name = "Guardião Corrompido"
    enemy.position = Vector3(2.5,1,-8)
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.75
    capsule.height = 2.3
    shape.shape = capsule
    enemy.add_child(shape)
    var body := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.78
    mesh.height = 2.25
    body.mesh = mesh
    body.position.y = 1.1
    body.material_override = _mat(Color("4d806c"))
    enemy.add_child(body)
    var eye_mat := _mat(Color("ff5b54"),0.25,true)
    for x in [-0.27,0.27]:
        var eye := MeshInstance3D.new()
        var e := SphereMesh.new()
        e.radius = 0.11
        eye.mesh = e
        eye.position = Vector3(x,1.55,-0.68)
        eye.material_override = eye_mat
        enemy.add_child(eye)
    add_child(enemy)

func _build_camera() -> void:
    camera_pivot = Node3D.new()
    add_child(camera_pivot)
    camera = Camera3D.new()
    camera.position = Vector3(0,4.5,8.5)
    camera.rotation_degrees = Vector3(-19,0,0)
    camera.current = true
    camera.fov = 70
    camera_pivot.add_child(camera)

func _build_ui() -> void:
    ui = CanvasLayer.new()
    add_child(ui)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.add_child(root)

    var hud := PanelContainer.new()
    hud.position = Vector2(24,20)
    hud.size = Vector2(350,130)
    hud.add_theme_stylebox_override("panel",_panel_style(Color(0.035,0.07,0.10,0.86)))
    root.add_child(hud)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation",7)
    hud.add_child(v)
    class_label = Label.new()
    class_label.add_theme_font_size_override("font_size",24)
    class_label.text = "LENDAS DE AETHER  •  GUERREIRO"
    v.add_child(class_label)
    hp_bar = ProgressBar.new()
    hp_bar.max_value = 100
    hp_bar.value = hp
    hp_bar.custom_minimum_size.y = 24
    hp_bar.show_percentage = false
    hp_bar.add_theme_stylebox_override("fill",_panel_style(Color("c84956")))
    v.add_child(hp_bar)
    status_label = Label.new()
    status_label.add_theme_font_size_override("font_size",17)
    status_label.text = "Nível 1  •  XP 0/100  •  Poções 3"
    v.add_child(status_label)

    var objective := Label.new()
    objective.text = "MISSÃO  •  Encontre o Cristal de Aether"
    objective.position = Vector2(390,30)
    objective.size = Vector2(500,44)
    objective.add_theme_font_size_override("font_size",22)
    objective.add_theme_color_override("font_color",Color("fff0c7"))
    root.add_child(objective)

    var move_hint := Label.new()
    move_hint.text = "DESLIZE O POLEGAR PARA ANDAR"
    move_hint.position = Vector2(32,620)
    move_hint.add_theme_font_size_override("font_size",15)
    move_hint.add_theme_color_override("font_color",Color("e7f3ff"))
    root.add_child(move_hint)

    attack_button = _make_button(root,"ATACAR",Vector2(-250,-170),Vector2(190,105),Color("a94450"))
    attack_button.pressed.connect(_attack)
    skill_button = _make_button(root,"HABILIDADE",Vector2(-250,-290),Vector2(190,105),Color("397da8"))
    skill_button.pressed.connect(_skill)
    var potion := _make_button(root,"POÇÃO  +35",Vector2(-465,-65),Vector2(155,78),Color("367d64"))
    potion.pressed.connect(_use_potion)
    var classes := _make_button(root,"CLASSES",Vector2(-170,24),Vector2(145,64),Color("65518c"))
    classes.pressed.connect(_show_class_select)
    for b in [attack_button,skill_button,potion,classes]:
        b.add_theme_font_size_override("font_size",22)

func _make_button(parent: Control, label: String, offset: Vector2, size: Vector2, color: Color) -> Button:
    var b := Button.new()
    b.text = label
    b.size = size
    b.position = Vector2(0,0)
    b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    b.offset_left = offset.x
    b.offset_top = offset.y
    b.offset_right = offset.x + size.x
    b.offset_bottom = offset.y + size.y
    b.add_theme_stylebox_override("normal",_panel_style(color))
    b.add_theme_stylebox_override("hover",_panel_style(color.lightened(0.15)))
    b.add_theme_stylebox_override("pressed",_panel_style(color.darkened(0.2)))
    b.add_theme_color_override("font_color",Color.WHITE)
    b.add_theme_color_override("font_hover_color",Color.WHITE)
    parent.add_child(b)
    return b

func _make_move_button(parent: Control, label: String, offset: Vector2) -> Button:
    var b := Button.new()
    b.text = label
    b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    b.offset_left = offset.x
    b.offset_top = offset.y
    b.offset_right = offset.x + 82
    b.offset_bottom = offset.y + 82
    b.add_theme_font_size_override("font_size",32)
    b.add_theme_stylebox_override("normal",_panel_style(Color(0.08,0.15,0.22,0.88)))
    b.add_theme_stylebox_override("pressed",_panel_style(Color("527e9f")))
    b.add_theme_color_override("font_color",Color.WHITE)
    parent.add_child(b)
    return b

func _panel_style(color: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.corner_radius_top_left = 18
    s.corner_radius_top_right = 18
    s.corner_radius_bottom_left = 18
    s.corner_radius_bottom_right = 18
    s.border_width_left = 2
    s.border_width_right = 2
    s.border_width_top = 2
    s.border_width_bottom = 2
    s.border_color = Color(0.8,0.88,1,0.45)
    return s

func _show_class_select() -> void:
    if class_panel:
        class_panel.queue_free()
    class_panel = PanelContainer.new()
    class_panel.set_anchors_preset(Control.PRESET_CENTER)
    class_panel.position = Vector2(-310,-185)
    class_panel.size = Vector2(620,370)
    class_panel.add_theme_stylebox_override("panel",_panel_style(Color(0.035,0.06,0.11,0.96)))
    ui.add_child(class_panel)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation",15)
    class_panel.add_child(col)
    var title := Label.new()
    title.text = "ESCOLHA SUA CLASSE"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",30)
    col.add_child(title)
    var sub := Label.new()
    sub.text = "Cada herói possui um estilo de combate único."
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sub.add_theme_font_size_override("font_size",17)
    col.add_child(sub)
    for name in ["Guerreiro","Mago","Arqueiro"]:
        var b := Button.new()
        b.text = name + "   •   " + class_data[name].skill
        b.custom_minimum_size = Vector2(560,72)
        b.add_theme_font_size_override("font_size",23)
        b.add_theme_stylebox_override("normal",_panel_style(class_data[name].color.darkened(0.55)))
        col.add_child(b)
        b.pressed.connect(func(): _choose_class(name))

func _choose_class(name: String) -> void:
    chosen_class = name
    class_label.text = "LENDAS DE AETHER  •  " + name.to_upper()
    skill_button.text = class_data[name].skill.to_upper()
    if class_panel:
        class_panel.queue_free()
        class_panel = null
    _notify(name + " escolhido! Explore o vale e derrote o Guardião.")

func _attack() -> void:
    if not enemy_alive:
        _notify("O caminho está livre. Encontre o cristal azul ao norte.")
        return
    if hero.global_position.distance_to(enemy.global_position) > 4.2:
        _notify("Chegue mais perto do Guardião!")
        return
    _damage_enemy(30)

func _skill() -> void:
    if not enemy_alive:
        _notify("Habilidade pronta. O Cristal está ao norte!")
        return
    if hero.global_position.distance_to(enemy.global_position) > 8.0:
        _notify("Aproxime-se do inimigo para usar a habilidade.")
        return
    _damage_enemy(int(class_data[chosen_class].damage))
    _notify(class_data[chosen_class].skill + "!")

func _damage_enemy(amount: int) -> void:
    enemy_hp = maxi(0,enemy_hp-amount)
    if enemy_hp == 0:
        enemy_alive = false
        enemy.queue_free()
        xp += 100
        level += 1
        _notify("Guardião derrotado! Nível 2 alcançado. Vá ao Cristal de Aether.")
    else:
        _notify("Acerto! O Guardião perdeu " + str(amount) + " de energia.")

func _use_potion() -> void:
    if potions <= 0:
        _notify("Você não tem mais poções.")
        return
    if hp >= 100:
        _notify("Sua vida já está cheia.")
        return
    potions -= 1
    hp = mini(100,hp+35)
    _notify("Poção utilizada: +35 de vida.")

func _update_hud() -> void:
    if hp_bar:
        hp_bar.value = hp
    if status_label:
        status_label.text = "Nível " + str(level) + "  •  XP " + str(xp) + "/100  •  Poções " + str(potions)

func _notify(message: String) -> void:
    if status_label:
        status_label.text = message

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            last_touch = event.position
            touch_look = event.position.x > get_viewport().get_visible_rect().size.x * 0.48 and event.position.y < 540
        else:
            touch_look = false
    elif event is InputEventScreenDrag:
        if touch_look and is_instance_valid(camera_pivot):
            camera_pivot.rotate_y(-event.relative.x * 0.006)
            camera.rotation.x = clamp(camera.rotation.x - event.relative.y * 0.003,-0.45,0.15)
