extends CharacterBody2D

@onready var sprite_2d: AnimatedSprite2D = $Sprite2D
@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D

var SPEED = 400.0
const JUMP_VELOCITY = -550.0
const ACCEL = 1500.0
var dead = false
var jump_multiplier = 1.0
const COYOTE_TIME = 0.15
var coyote: float = 0.0
var spawn_point = Vector2.ZERO
@export var gear_texture: Texture2D
var character_direction : Vector2
var player_gravity: float = 1000.0
var can_dash = true
var hook_pos = Vector2()
var hooked  = false
var rope_length = 500
var current_rope_length
var gravity1 = 100
var motion = Vector2()
var can_hook = false
var can_walljump = false

func gravity():
	motion.y += gravity1
	
func _physics_process(delta: float) -> void:
	gravity()
	# Add the gravity.
	if is_on_floor():
		SPEED = 200
	if not is_on_floor():
		velocity.y += player_gravity * delta
		SPEED = 175

	if is_on_floor() or is_on_wall_only():
		can_dash = true
		coyote = COYOTE_TIME
	else:
		coyote -= delta
	
	hook()
	queue_redraw()
	if hooked:
		motion = velocity
		swing(delta)
		velocity = motion * 0.975
		if velocity.x != 0:
			sprite_2d.flip_h = velocity.x > 0
		move_and_slide()
		return
	
		
	
	# Handle jump
	if Input.is_action_just_pressed("ui_up") and coyote > 0:
		if is_on_wall_only() and can_walljump == false:
			velocity.y = JUMP_VELOCITY * jump_multiplier
			coyote = 0.0
		else:
			velocity.y = JUMP_VELOCITY * jump_multiplier
			coyote = 0.0

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = move_toward (velocity.x, direction * SPEED, ACCEL * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		
	if Input.is_action_just_pressed('dash') and can_dash == true:
		can_dash = false
		SPEED *= 5
		velocity.x = direction * SPEED
		
	if is_on_wall_only() and velocity.y > 0 and can_walljump == true:
		player_gravity = 75
	else:
		player_gravity = get_gravity().y

	if is_on_wall_only() and velocity.y > 0 and can_walljump == true:
		sprite_2d.play("wall_slide")
		set_hitbox(Vector2(26, 52), Vector2(0.0, -15.5))
	elif not is_on_floor():
		sprite_2d.play("jump")
		set_hitbox(Vector2(26, 44), Vector2(0.0, -11.5))
	elif Input.is_action_pressed("ui_down"):
		sprite_2d.play("crouch")
		set_hitbox(Vector2(26, 34), Vector2(0.0, -6.5))
	elif direction != 0:
		sprite_2d.play("walk")
		set_hitbox(Vector2(26, 52), Vector2(0.0, -15.5))
	else:
		sprite_2d.play("idle")
		set_hitbox(Vector2(26, 52), Vector2(0.0, -15.5))
	
	if global_position.y > 635:
		death()
#	var was_on_floor = is_on_floor()
	move_and_slide()

#	if not was_on_floor and is_on_floor():
#		_on_land()
		
	var isRight = velocity.x > 0
	if velocity.x != 0:
		sprite_2d.flip_h = isRight

func _ready():
	#$raycast/RayCast01.add_exception(self)
	current_rope_length = rope_length
	spawn_point = global_position
	player_gravity = get_gravity().y

func activate_jump_boost():
	jump_multiplier = 1.2
func activate_grappling_hook():
	can_hook = true
func activate_wall_jump():
	can_walljump = true
	
func death():
	if dead:
		return
	dead = true
	$Sprite2D.hide()
	set_physics_process(false)
	$deathring.show()
	$AnimationPlayer.play("deathani")
	$Camera2D.add_trauma(1.0)
	await get_tree().create_timer(0.8).timeout
	while not Input.is_anything_pressed():
		await get_tree().process_frame
	spawn_player(spawn_point)
	
func _process(delta: float) -> void:
	$deathring.rotation += 3 * delta

func set_checkpoint(pos):
	spawn_point = pos

func spawn_player(pos):
	#var tween = create_tween()
	#$AnimationPlayer.play_backwards("deathani")
	#tween.tween_property($deathring, "global_position", spawn_point, 0.2)
	#await tween.finished
	$Camera2D.add_trauma(0.7)
	global_position = spawn_point
	$deathring.position = Vector2.ZERO
	velocity = Vector2.ZERO
	$deathring.hide()
	var tween2 = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var gears: Array[Sprite2D] = []
	for i in 14:
		var g = Sprite2D.new()
		g.texture = gear_texture
		g.scale = Vector2(0.15, 0.15) # Adjust to make the gears small like pixels
		g.position = Vector2(randf_range(-75, 75), randf_range(-75, 75))
		add_child(g)
		gears.append(g)
		tween2.tween_property(g, "position", Vector2(0, -10), 0.22)
		tween2.tween_property(g, "rotation", randf_range(-4.0, 4.0), 0.22)

	await tween2.finished

	for g in gears:
		g.queue_free()
	set_physics_process(true)
	await get_tree().physics_frame
	dead = false
	$Sprite2D.show()
	

func set_hitbox(new_size: Vector2, new_offset: Vector2) -> void:
	if collision_shape_2d.shape.size != new_size:
		collision_shape_2d.shape.size = new_size
		collision_shape_2d.position = new_offset
	
func hook():
	$raycast.look_at(get_global_mouse_position())
	if Input.is_action_just_pressed("hook") and can_hook == true:
		var target = get_hook_pos()
		if target != null:
			hook_pos = target
			hooked = true
			current_rope_length = global_position.distance_to(hook_pos)
	if Input.is_action_just_released("hook") and hooked == true:
		hooked = false
		
func get_hook_pos():
	for raycast in $raycast.get_children():
		if raycast.is_colliding():
			return raycast.get_collision_point()

func swing(delta):
	var radius = global_position - hook_pos
	var dist = radius.length()
	if dist < 10.0:
		return
	var input_dir = Input.get_axis("ui_left", "ui_right")
	motion.x += input_dir * 600.0 * delta
	if dist >= current_rope_length:
		var dir_out = radius.normalized()
		var radial_outward = motion.dot(dir_out)
		if radial_outward > 0.0:
			motion -= dir_out * radial_outward
		var stretch = dist - current_rope_length
		motion -= dir_out * stretch * 10.0

func _draw():
	var pos = global_position
	if hooked:
		draw_line(Vector2(0, -16), to_local(hook_pos), Color(0.769, 0.848, 0.946, 1.0), 3, true)

#func _on_land():
#	$Sprite2D.scale = Vector2(0.78, 0.42) # 0.6 * 1.3 and 0.6 * 0.7
#	var t = create_tween()
#	t.tween_property($Sprite2D, "scale", Vector2(0.6, 0.6), 0.2).set_trans(Tween.TRANS_ELASTIC)
	
