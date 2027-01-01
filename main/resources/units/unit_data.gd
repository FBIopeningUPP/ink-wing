class_name  UnitData
extends Resource

enum UnitKind {FIGHTER, BOMBER, GUNSHIP, TURRET, TANK, FACTORY, AIRFIELD, HQ}

@export var display_name: String = "Plane"
@export var kind: UnitKind = UnitKind.FIGHTER
@export var texture: Texture2D
@export var cost: int = 50
@export var bounty: int = 30 
@export var is_boss: bool = false

@export_group("Health")
@export var max_hp: float = 100

@export_group("Flight")
@export var speed: float = 130
@export var turn_speed: float = 4.5
@export var orbit_radius: float = 48

@export_group("Combat")
@export var max_ammo: int = 20
@export var damage_vs_air: float = 15
@export var damage_vs_ground: float = 5
@export var fire_range: float = 210
@export var fire_rate: float = 2.5
@export var fire_cone_degrees: float = 28
@export var projectile_speed: float = 520
